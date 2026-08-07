-- `rooms.last_activity_at` solo se actualizaba en `join_room()`. Eso hace que
-- `expire_inactive_rooms()` (spec §1: "código de sala con expiración") mida
-- "hace cuánto se sumó el último miembro" en vez de "hace cuánto hay
-- actividad real" — una sala con gente activa votando y mandando heartbeat
-- igual expiraría si nadie se vuelve a unir. Este trigger la bumpea en cada
-- insert/update de `members` (join, voto, heartbeat), reforzado en el
-- servidor para no depender de que el cliente se porte bien.

create or replace function public._bump_room_activity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.rooms set last_activity_at = now() where code = new.room_code;
  return new;
end;
$$;

drop trigger if exists members_bump_room_activity on public.members;

create trigger members_bump_room_activity
  after insert or update on public.members
  for each row
  execute function public._bump_room_activity();
