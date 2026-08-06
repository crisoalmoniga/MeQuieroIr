# Me quiero ir

**Slogan:** Avisá cuando te quieras tomar el palo.

App para grupos (2+ personas) que salen juntos. En vez de que una persona decida por todos, cada uno indica en la app cuándo quiere irse. Cuando **todos** los miembros activos del grupo lo indicaron, el grupo sabe que es momento de irse.

---

## 1. Reglas del producto

- **Sin login.** Se entra con nombre + código de sala (5 caracteres).
- **Votación unánime.** El grupo está "listo" cuando el 100% de los miembros *activos* votó "me quiero ir".
- **Voto reversible.** Cualquiera puede destocar su voto en cualquier momento.
- **Sin límite de tiempo.** El voto queda pendiente indefinidamente.
- **Ausencia automática, sin acción manual.** Si un dispositivo deja de emitir señal de vida (sin conexión, sin batería, app cerrada, o fuera de rango de Bluetooth) por más de un umbral (~15-20 min en producción), pasa a "ausente" y deja de contar para la unanimidad. Si vuelve, reingresa activo automáticamente. Nadie tiene que "marcar" a nadie a mano.
- **Reconexión transparente.** Cada dispositivo guarda su identidad localmente; al reabrir la app, vuelve solo a su grupo.
- **Código de sala con expiración.** La sala se cierra sola tras un período de inactividad, para que los códigos no queden dando vueltas indefinidamente.

## 2. Stack

- **Framework:** Flutter (Dart) — una sola base de código para iOS y Android, mejor soporte de Bluetooth en segundo plano que alternativas cross-platform.
- **Backend (modo online):** Supabase — sincronización en tiempo real del estado del grupo, Row Level Security para que cada dispositivo solo pueda escribir su propio voto.
- **Conexión local (modo offline):** BLE (Bluetooth Low Energy) puro, vía `flutter_blue_plus` o equivalente — elegido en vez de Multipeer Connectivity (solo iOS) o Nearby Connections (solo Android) para que un iPhone y un Android puedan sincronizar entre sí sin fricción.

## 3. Arquitectura híbrida (online / offline)

La app decide automáticamente qué canal usar, sin que el usuario lo note:

1. **Con conexión a internet:** el estado del grupo (miembros, votos, últimos "vistos") se sincroniza en tiempo real contra Supabase.
2. **Sin conexión:** los dispositivos cercanos se descubren por BLE y sincronizan su copia local del estado directamente entre sí.
3. **Modo mesh:** el estado se "contagia" de dispositivo en dispositivo — si A se cruza con B, y luego B se cruza con C, C termina enterándose del voto de A sin haber estado nunca cerca de A.

### Protocolo de sincronización

- Cada evento (voto, heartbeat) lleva **timestamp**. Ante versiones distintas del estado, gana la más reciente (*last-write-wins* por evento, no por documento completo).
- El voto de cada persona **solo lo puede escribir esa persona** — ni otro dispositivo, ni el propio backend, pueden pisar el voto de un tercero.
- Al cruzarse dos dispositivos por BLE, intercambian solo el delta (lo que cambió), no el estado completo, para que sea rápido y liviano.

## 4. Seguridad (versión inicial, liviana)

- **Código de sala obligatorio** para unirse (5 caracteres, generado al azar).
- **Expiración de sala** tras un período de inactividad configurable.
- **Voto atado al dispositivo** que lo generó — la interfaz nunca permite escribir el voto de otro miembro.
- **Tráfico cifrado** (HTTPS/TLS) en el modo online — no tiene costo adicional de desarrollo, se activa por default.
- **Row Level Security en Supabase**, reforzado del lado del servidor (no solo validado en el cliente, que siempre se puede manipular).

> **Fuera de alcance por ahora** (evaluar si aparece abuso real en el uso):
> claves criptográficas por dispositivo (firma de voto con par de claves pública/privada) y cifrado avanzado a nivel BLE. Quedan documentadas como próximo paso si se necesita blindar más la identidad de cada voto.

## 5. Etapas de desarrollo

1. **Modo online.** Portar la lógica ya validada en el prototipo (crear/unirse a sala, votar, destocar voto, ausencia automática, reconexión) a Flutter + Supabase. Esto ya da una app usable en cualquier lugar con señal.
2. **Descubrimiento BLE.** Que los dispositivos se detecten entre sí cuando están cerca, sin sincronizar estado todavía — solo confirmar que "se ven".
3. **Sincronización de estado por BLE.** Implementar el intercambio de deltas descrito en el protocolo (punto 3).
4. **Modo híbrido.** La app elige automáticamente el canal (internet si hay, BLE si no) de forma transparente para el usuario.

## 6. Referencia de diseño (del prototipo web ya validado)

- **Paleta:** fondo violeta-tinta muy oscuro (`#120f1c`), superficie (`#1e1830`), texto principal (`#F1EEFA`), texto muted (`#8B84A8`). Acentos: violeta (`#8B5CF6`, marca), cyan (`#22D3EE`, estado activo/conectado), magenta (`#F0559C`, estado "quiere irse" y resplandor de la puerta al abrirse).
- **Elemento de marca:** una puerta de dos hojas que se abre con una animación 3D cuando el grupo llega a unanimidad, con un resplandor violeta-magenta detrás.
- El prototipo funcional en React (lógica de sala, voto, ausencia y reconexión) sirve como referencia de comportamiento al portarlo a Flutter — no es necesario rediseñar la lógica de producto, solo la implementación técnica.

---

*Documento de partida para desarrollo con Claude Code. Las decisiones de seguridad avanzada (firmas criptográficas, cifrado BLE reforzado) quedan documentadas como extensión futura, no como parte del MVP.*
