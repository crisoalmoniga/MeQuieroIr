# Backend Supabase — "Me quiero ir"

Implementa la etapa 1 del spec (`docs/spec.md`): modo online, sin login,
con voto atado al dispositivo y reforzado por Row Level Security.

## 1. Crear el proyecto

1. Creá un proyecto en https://supabase.com (o usá uno existente).
2. **Habilitá el login anónimo**: *Authentication → Sign In / Providers →
   Anonymous Sign-Ins → Enable*. Es indispensable: la app identifica cada
   dispositivo con una sesión anónima de Supabase Auth (`auth.uid()`), sin
   pedir email ni contraseña. Esa sesión persiste sola entre reinicios de la
   app, que es justamente el mecanismo de "reconexión transparente" del spec
   (§1) — no hace falta guardar nada aparte a mano.

## 2. Aplicar el schema

Corré las migraciones de `supabase/migrations/` (en orden: `0001_init.sql`,
`0002_bump_room_activity.sql`) contra tu proyecto. Dos formas:

- **SQL Editor del dashboard**: pegá el contenido del archivo y ejecutalo.
- **Supabase CLI**:
  ```bash
  supabase link --project-ref <tu-project-ref>
  supabase db push
  ```

Esto crea:
- `rooms` / `members` con Row Level Security habilitado.
- Políticas donde cada dispositivo solo puede escribir su propia fila
  (`device_id = auth.uid()`), y solo puede leer salas/miembros de las que
  ya es parte (el código de sala no se puede enumerar vía la API).
- `create_room(p_name)` y `join_room(p_code, p_name)`, las únicas funciones
  que pueden crear la primera membresía (porque para unirte necesitás
  validar que la sala existe antes de tener permiso de leer `rooms`).
- `expire_inactive_rooms(p_after)` para el cierre automático de salas
  inactivas (spec §1).
- Alta de `members` en la publicación `supabase_realtime`, para que los
  votos y heartbeats se propaguen en vivo a todos los dispositivos de la
  sala.

## 3. Expiración automática de salas

`expire_inactive_rooms()` no se dispara sola. Opciones:

- **pg_cron** (si tu plan de Supabase lo tiene disponible):
  ```sql
  select cron.schedule(
    'expire-inactive-rooms',
    '0 * * * *', -- cada hora
    $$ select public.expire_inactive_rooms(interval '48 hours'); $$
  );
  ```
- **Edge Function programada** (Supabase Scheduled Functions) que llame a
  `expire_inactive_rooms` con la `service_role` key.

Ajustá el intervalo (`48 hours` acá) al umbral que definan para producción.

## 4. Credenciales para la app Flutter

Necesitás, de *Project Settings → API*:
- `Project URL` → `SUPABASE_URL`
- `anon public` key → `SUPABASE_ANON_KEY`

Ver el README raíz para cómo pasárselas a la app.
