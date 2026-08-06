-- "Me quiero ir" — esquema inicial (etapa 1: modo online con Supabase).
--
-- Requisito previo en el dashboard del proyecto:
--   Authentication > Sign In / Providers > habilitar "Allow anonymous sign-ins".
-- Sin eso, auth.signInAnonymously() falla y ningún dispositivo puede
-- identificarse ante las políticas de abajo.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Tablas
-- ---------------------------------------------------------------------------

create table if not exists public.rooms (
  code text primary key check (code ~ '^[A-Z2-9]{5}$'),
  created_at timestamptz not null default now(),
  last_activity_at timestamptz not null default now()
);

create table if not exists public.members (
  device_id uuid not null default auth.uid(),
  room_code text not null references public.rooms (code) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 40),
  voted boolean not null default false,
  last_seen timestamptz not null default now(),
  joined_at timestamptz not null default now(),
  primary key (room_code, device_id)
);

create index if not exists members_room_code_idx on public.members (room_code);

-- ---------------------------------------------------------------------------
-- Row Level Security
--
-- Modelo: el código de sala es el único secreto. Nadie puede leer `rooms` o
-- `members` de una sala de la que todavía no es miembro (evita enumerar
-- códigos o espiar salas ajenas), y cada dispositivo solo puede escribir su
-- propia fila de voto — ni otro dispositivo ni el propio cliente pueden
-- pisar el voto de un tercero, reforzado acá en el servidor, no solo en la UI.
-- ---------------------------------------------------------------------------

alter table public.rooms enable row level security;
alter table public.members enable row level security;

create policy "rooms: members can read their room"
  on public.rooms for select
  to authenticated
  using (
    code in (select room_code from public.members where device_id = auth.uid())
  );

create policy "rooms: members can bump activity"
  on public.rooms for update
  to authenticated
  using (
    code in (select room_code from public.members where device_id = auth.uid())
  )
  with check (
    code in (select room_code from public.members where device_id = auth.uid())
  );

create policy "members: room members can read each other"
  on public.members for select
  to authenticated
  using (
    device_id = auth.uid()
    or room_code in (select room_code from public.members where device_id = auth.uid())
  );

create policy "members: device can insert itself"
  on public.members for insert
  to authenticated
  with check (device_id = auth.uid());

create policy "members: device can update itself"
  on public.members for update
  to authenticated
  using (device_id = auth.uid())
  with check (device_id = auth.uid());

create policy "members: device can delete itself"
  on public.members for delete
  to authenticated
  using (device_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Funciones (security definer): crear/unirse tienen que hacer 2 escrituras
-- atómicas (sala + membresía, o validar existencia + membresía) y `rooms`
-- no es legible todavía por quien se quiere unir, así que no alcanza con
-- políticas de RLS solas para ese primer paso.
-- ---------------------------------------------------------------------------

create or replace function public._generate_room_code()
returns text
language plpgsql
as $$
declare
  -- Sin caracteres ambiguos (I, O, 0, 1), igual que el prototipo web.
  alphabet text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  candidate text;
  i int;
  tries int := 0;
begin
  loop
    candidate := '';
    for i in 1..5 loop
      candidate := candidate || substr(alphabet, floor(random() * length(alphabet) + 1)::int, 1);
    end loop;
    exit when not exists (select 1 from public.rooms where code = candidate);
    tries := tries + 1;
    if tries > 20 then
      raise exception 'no_unique_code';
    end if;
  end loop;
  return candidate;
end;
$$;

create or replace function public.create_room(p_name text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated';
  end if;
  if p_name is null or char_length(trim(p_name)) = 0 then
    raise exception 'invalid_name';
  end if;

  v_code := public._generate_room_code();
  insert into public.rooms (code) values (v_code);
  insert into public.members (device_id, room_code, name)
    values (auth.uid(), v_code, trim(p_name));

  return v_code;
end;
$$;

create or replace function public.join_room(p_code text, p_name text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(trim(p_code));
begin
  if auth.uid() is null then
    raise exception 'not_authenticated';
  end if;
  if p_name is null or char_length(trim(p_name)) = 0 then
    raise exception 'invalid_name';
  end if;
  if not exists (select 1 from public.rooms where code = v_code) then
    raise exception 'room_not_found';
  end if;

  insert into public.members (device_id, room_code, name)
    values (auth.uid(), v_code, trim(p_name))
  on conflict (room_code, device_id)
    do update set name = excluded.name, voted = false, last_seen = now();

  update public.rooms set last_activity_at = now() where code = v_code;
end;
$$;

grant execute on function public.create_room(text) to authenticated;
grant execute on function public.join_room(text, text) to authenticated;

-- Expiración de salas inactivas (spec §1: "código de sala con expiración").
-- No se auto-programa acá: hay que llamarla periódicamente, por ejemplo con
-- pg_cron (ver supabase/README.md) o un Edge Function con su propio cron.
create or replace function public.expire_inactive_rooms(p_after interval default interval '48 hours')
returns void
language sql
security definer
set search_path = public
as $$
  delete from public.rooms where last_activity_at < now() - p_after;
$$;

grant execute on function public.expire_inactive_rooms(interval) to service_role;

-- ---------------------------------------------------------------------------
-- Realtime: los cambios en `members` (voto, heartbeat, altas/bajas) se
-- publican a los clientes suscritos a ese room_code. Sigue las mismas
-- políticas de RLS de arriba.
-- ---------------------------------------------------------------------------

alter publication supabase_realtime add table public.members;
