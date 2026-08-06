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
(habilitar login anónimo, aplicar `supabase/migrations/0001_init.sql`,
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
supabase/
  migrations/0001_init.sql  schema, RLS, RPCs de crear/unirse, expiración
docs/spec.md                 spec de producto completo
reference/salimos.jsx        prototipo React original (referencia de comportamiento)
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

- No se pudo compilar ni correr la app en este entorno (no hay Flutter SDK
  instalado acá) — correr `flutter analyze` y probar en un dispositivo/
  emulador real antes de considerarlo terminado.
- Etapas 2-4 del spec (BLE, sync mesh, modo híbrido).
