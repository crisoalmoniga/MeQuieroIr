# Me quiero ir

> Avisá cuando te quieras tomar el palo.

App para grupos que salen juntos: cada uno vota "me quiero ir" desde su
teléfono, y cuando el 100% de los miembros *activos* votó, el grupo sabe
que es momento de irse. Ver el detalle de producto en
[`docs/spec.md`](docs/spec.md).

Este repo implementa la **etapa 1** del spec: modo online, Flutter +
Supabase, con la lógica de sala portada del prototipo React de referencia
en [`reference/salimos.jsx`](reference/salimos.jsx) (crear/unirse a sala,
votar, destocar voto, ausencia automática, reconexión, puerta animada).
Las etapas 2-4 (descubrimiento BLE, sync mesh offline, modo híbrido) quedan
para después.

## Requisitos

- Flutter SDK ≥ 3.19 (canal stable) con soporte para Android y/o iOS.
- Un proyecto de Supabase.

## 1. Backend (Supabase)

Ver [`supabase/README.md`](supabase/README.md) para el paso a paso completo
(habilitar login anónimo, aplicar las migraciones de `supabase/migrations/`,
programar la expiración de salas inactivas).

## 2. Generar los proyectos de plataforma

Este repo trae `lib/` y `pubspec.yaml` pero no las carpetas `android/`,
`ios/`, etc. — se generan localmente para no versionar boilerplate
específico de cada máquina:

```bash
flutter create --org com.mequieroir --project-name mequieroir .
```

Es seguro correrlo sobre el repo ya clonado: agrega las carpetas de
plataforma sin tocar `lib/` ni `pubspec.yaml` existentes.

Como `android/`/`ios/` no se versionan, el ícono y el splash screen
generados (ver [sección más abajo](#ícono-y-splash-screen)) tampoco quedan
guardados ahí — después de correr `flutter create`, generalos una vez con:

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## 3. Credenciales de Supabase

Creá un `env.json` (no se versiona, ver `.gitignore`) al lado de
`pubspec.yaml`:

```json
{
  "SUPABASE_URL": "https://tu-proyecto.supabase.co",
  "SUPABASE_ANON_KEY": "tu-anon-key"
}
```

## 4. Correr la app

```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```

Si `env.json` falta o está vacío, la app lo avisa en pantalla en vez de
fallar en silencio.

**Windows:** si el proyecto y el SDK de Flutter viven en discos distintos
(ej. proyecto en `D:\` y Flutter en `C:\`), el build de Android puede fallar
raro por un bug del compilador incremental de Kotlin al resolver rutas
relativas entre discos. Si te pasa, agregá `kotlin.incremental=false` a
`android/gradle.properties` — pierde caché entre builds (compila un poco más
lento) pero no afecta el resultado.

## Estructura

```
lib/
  config/env.dart          credenciales de Supabase (dart-define)
  models/member.dart       Member / MemberStatus (con cálculo de "ausente")
  services/room_service.dart  auth anónima, crear/unirse/votar/heartbeat, realtime
  screens/salimos_home.dart   máquina de estados (landing ↔ sala), portada de Salimos.jsx
  screens/landing_view.dart   UI: crear grupo / unirse por código
  screens/room_view.dart      UI: sala, lista de miembros, botón de voto
  widgets/door_animation.dart puerta 3D que se abre en unanimidad
  theme/colors.dart            paleta del prototipo (spec §6)
assets/branding/              logo fuente para ícono/splash (ver abajo)
supabase/
  migrations/0001_init.sql  schema, RLS, RPCs de crear/unirse, expiración
  migrations/0002_bump_room_activity.sql  trigger: bumpea last_activity_at en cada voto/heartbeat
docs/spec.md                 spec de producto completo
reference/salimos.jsx        prototipo React original (referencia de comportamiento)
```

## Ícono y splash screen

Generados con `flutter_launcher_icons` y `flutter_native_splash` a partir de
`assets/branding/` (la puerta de dos hojas con el resplandor violeta-magenta
del spec §6). Si cambiás alguno de esos PNG, regenerá ambos con:

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Decisiones de diseño relevantes

- **Identidad de dispositivo = sesión anónima de Supabase Auth.** El
  prototipo React guardaba un `deviceId` random en `localStorage`. Acá esa
  identidad *es* la sesión anónima (`auth.uid()`), que persiste sola entre
  reinicios de la app — cubre "reconexión transparente" (spec §1) sin
  necesidad de un storage local aparte, y de paso es lo que permite que
  RLS pueda decir "cada dispositivo solo edita su propio voto" sin
  confiar en nada que mande el cliente.
- **Sin polling.** El prototipo pollea la sala cada 2.5s; acá se reemplaza
  por una suscripción Realtime de Supabase sobre la tabla `members`.
- **`rooms`/`members` no son legibles hasta ser miembro.** Ni el código de
  sala ni los votos de una sala ajena se pueden leer vía la API sin ya
  pertenecer a ella — por eso crear/unirse pasan por funciones RPC
  (`create_room`, `join_room`) en vez de inserts directos desde el cliente.

## Pendiente / próximos pasos

- `flutter analyze`, `flutter test` y `flutter build apk --debug` corren
  limpios (verificado en CI/dev container). Falta probarla en un
  dispositivo/emulador real contra un proyecto Supabase real — eso requiere
  credenciales de un proyecto (ver sección 3) que todavía no se generaron.
- Programar `expire_inactive_rooms()` con pg_cron o una Edge Function
  programada (ver `supabase/README.md` §3) — la función y el trigger que
  mantiene `last_activity_at` al día ya están, pero nada la dispara todavía.
- Etapas 2-4 del spec (BLE, sync mesh, modo híbrido).
