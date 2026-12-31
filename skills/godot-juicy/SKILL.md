---
name: godot-juicy
description: >-
  Hace jugoso (juicy) un juego Godot 4: camera shake, hit-stop, squash de
  impacto, partículas, estelas 3D, post-process, screen flash, knockback visual,
  hooks de SFX, sonidos de UI. Packed scenes, perillas @export, solo presentación. Usar cuando el usuario
  quiere juicy, jugoso, feel, camera shake, VFX, GPUParticles, feedback de
  golpe, post-process o /add-juicy. No es puntaje ni QA visual de UI.
---

# Godot — juicy (jugoso)

Presentación que hace que un hit, un salto o un UI **se sienta jugoso**. No es gameplay (vidas, spawn, puntaje) ni un pase de fidelidad UI ([godot-visual-qa](../godot-visual-qa/SKILL.md)).

Composición: [godot-composition-first](../godot-composition-first/SKILL.md). Motion de escala/pose: [godot-animation](../godot-animation/SKILL.md) (12 principios; Tween **o** `AnimationPlayer` según el clip). Shaders: [assets.md](../godot-composition-first/assets.md). Recetas: [catalog.md](catalog.md). Pedido acotado: command `/add-juicy`.

**Un momento entero** (una muerte, un poder, una captura, un final), o un efecto que quedó plano, barato o sin peso: primero [godot-vfx-direction](../godot-vfx-direction/SKILL.md), que dice qué se anticipa, qué pega y qué queda. **Un golpe que no se siente** (el enemigo ni se entera, el arma lo atraviesa): [godot-impact-direction](../godot-impact-direction/SKILL.md), con código 3D para la reacción del cuerpo y la cámara. Acá están las piezas.

**No** hace falta un subagente aparte: implementa `studio-developer` (o este chat si son 1–3 archivos) con esta skill.

## Qué es / qué no

| Sí | No |
|----|----|
| Shake de cámara, flash, partículas, pass de post, squash, hit-stop **visual**, whoosh de SFX | Mutar HP, spawn, puntaje, autoridad de red |
| Un packed scene / hijo por efecto | Un `World.gd` que tira partículas + puntúa |
| Perillas `@export` (trauma, decay, amount, duration) | Magia en el `.gd` |
| Cada peer pinta lo jugoso | Meter juicy en `addons/mp_kit` o en el snapshot de reglas |

En MP: el servidor decide **si** hubo hit; el cliente (y el listen host) pintan el FX. Mismo código 1P (`OfflineMultiplayerPeer`). Un servidor dedicado no pinta nada.

## Elegí herramienta (por efecto)

No hay default. Evaluá el clip, igual que en animación.

| Efecto | Herramienta típica |
|--------|-------------------|
| Squash, punch, fade, knockback **visual** | Tween + `@export`, o `AnimationPlayer` si hay varios tracks |
| Una parte blanda que tiembla donde la golpean (3D: un sombrero, una panza, una gelatina) | `push(direction * speed, hit_point)` de JiggleKit (`godot-jiggle-kit`) |
| Cámara | Hijo `CameraShake` sobre `Camera2D`/`Camera3D` (`offset` / `h_offset`, no pelear con el follow) |
| Impacto / dust / sparks | `GPUParticles2D` / `GPUParticles3D` one-shot (o CPU si el presupuesto es bajo) |
| Una estela detrás de una espada, un proyectil, una rueda (3D) | `TrailFx` ([trail_fx.gd](trail_fx.gd): el `Trail3D` de Godot 4.8 con dos de sus fallas corregidas), que emite solo mientras se mueve rápido: [catálogo](catalog.md#estela-3d-godot-48). En 2D no hay: un `Line2D` al que le das los puntos |
| Un tajo, garras, una estela con borde de fuego o que deforma lo de atrás, un círculo mágico (2D o 3D) | StrokeKit: skill [godot-stroke-kit](../godot-stroke-kit/SKILL.md), `/add-stroke`. No escribas otro shader |
| Fuego que arde un rato: una fogata, una antorcha, un enemigo o un título en llamas (2D o 3D) | FireKit: skill [godot-fire-kit](../godot-fire-kit/SKILL.md), `/add-fire`. Las chispas, el humo y el sonido van acá |
| Flash / viñeta / hit tint | `ColorRect` + modulate, o un pass |
| Bloom, grain, chromatic, freeze-frame look | Pass packed (`BackBufferCopy` + `ColorRect` + shader). Catálogo Godot Shaders / port Shadertoy |
| 3D: un anillo de onda expansiva donde hay una explosión, destellos, desenfoque de velocidad, profundidad de campo, rayos de sol, viñeta (también en la web) | `PostStack` de PostKit (`fire(punto, fuerza, kick)`; `godot-post-kit`, `/add-post`) |
| Hit-stop | Corto y **local al visual** (pausar `AnimationPlayer` / partículas). `Engine.time_scale` solo en 1P y con restore; en MP es peligroso |
| Audio | `AudioStreamPlayer` hermano, no adentro del shader |
| Sonidos de botones y menús | Los sonidos del propio `Theme` (Godot 4.8+), una vez para todos los botones: [catálogo](catalog.md#sonidos-de-ui-godot-48) |

Combinar está bien: shake + partículas + squash en el mismo evento, cada uno un nodo.

## Árbol

```
Actor
├── Visual
├── JuicyHit.tscn      # squash / flash local
└── ImpactBurst.tscn   # GPUParticles one-shot

World
├── Camera2D
│   └── CameraShake    # offset
└── PostFxStack        # CanvasLayer; un hijo = un pass
```

El actor **orquesta** (`play_hit()` llama hijos). El hijo no lee HP.

## Intensidad

Si el usuario no dice cuánto: preguntá **sutil / medio / mucho**. Default **medio**. No apiles 8 pases “porque juicy”.

## Anti-patrones

- `Engine.time_scale = 0.2` en dedicated o en todos los peers sin criterio.
- Mover `global_position` de la cámara para el shake (rompe follow).
- Shader de otro título (CRT, wrap) copiado “de memoria”.
- FX que spawnea gameplay o suma puntos.
- Un autoload `JuicyManager` para el hit de *este* actor.
- Un flash o un tinte que tweenea el cielo o el `Environment`: un tween escribe en cada frame, y cada cambio del cielo recalcula su luz. Va un `ColorRect` o un pass.
- Un efecto que frena el input (un hit-stop largo, una cinemática) sin tope: siempre lo devuelve, con un tope de tiempo y un `release_now()`.
- Avisos y animaciones que se pisan: una [cola de presentación](../godot-composition-first/patterns.md#cola-de-presentación).

Playtest: lo jugoso se **juega** (skill `godot-playtest`, módulo [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest)), no se unit-testea.
