---
name: godot-fire-kit
description: >-
  Fuego 2D y 3D: fogata, antorcha, un enemigo en llamas, un aro o un título que arde; web
  incluida. Addon FireKit: un Flames3D o Flames2D es un fluido chico cuyas llamas suben, se
  retuercen y quedan atrás al moverse; quema una línea, un aro que se llena como una carga, un
  dibujo (letras, runas, un logo) o las mallas de las que cuelga, desde los pies. Seis estilos
  (natural, carmesí, azul, verde, negro, dibujo animado) y vista previa en el editor. Usar para
  prender fuego a algo, quemar a un enemigo, una mecha, una vela, un incendio, un portal o un
  círculo de fuego, una barra de carga que arde o /add-fire. No es el daño por quemadura ni humo,
  chispas o explosiones (godot-juicy). Un látigo o un tajo de fuego: StrokeKit. El aire que
  ondula sobre el fuego: FilterKit.
---

# Godot — fuego (FireKit)

Addon `addons/fire_kit/` en el proyecto del **juego**. Referencia: `addons/fire_kit/README.md`.

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project fire_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

No hay plugin que habilitar. Pedido acotado: `/add-fire`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **No escribas un shader ni un sistema de partículas para las llamas.** Elegí `shape` y un `FlameStyle`. Un look nuevo es un estilo copiado de `addons/fire_kit/styles/` a las carpetas del juego; nunca edites los del kit en su lugar.
- **Primero el tamaño:** `flame_height`. Todo lo demás crece con ella. Un fuego grande pide menos `speed`.
- **`burning` prende y apaga; no lo escondas.** Con `burning = false` las llamas se apagan solas y después no cuesta nada. `visible = false` lo corta de golpe.
- **`lit` es una carga, no un brillo.** Dice hasta dónde llegó el fuego. Para más o menos fuego, `strength`.
- **Un cuerpo en llamas:** el `Flames3D` cuelga del cuerpo con `shape` en `Bodies`. El daño por segundo, cuándo se prende y cuándo se apaga son del juego. Bajá `covers` si el personaje deja de leerse.
- **La luz vende el fuego.** Una `OmniLight3D` en `light`, con sombra si es una fogata. En un teléfono, sin sombra.
- **Lo que falta para una fogata de verdad:** chispas (`GPUParticles3D`, sin sombra), sonido, y el aire que ondula arriba (`ScreenWarp3D` de FilterKit). El juego los pone; el ejemplo tiene las chispas.
- **El viento es uno solo.** Si el juego tiene GrassKit o MistKit, pasale a `wind` el mismo viento.
- **En la web o en un teléfono:** `resolution` en 128 o 192, y pocos cuerpos en llamas a la vez. El primer fuego compila su shader: con WarmupKit, precalentalo.
- **Quemar a alguien es un momento, no solo llamas:** qué se anticipa, qué pega y qué queda, en [godot-vfx-direction](../godot-vfx-direction/SKILL.md).
- **En multijugador** cada máquina dibuja el suyo: sincronizá que está prendido, no las llamas.

## Cuál uso

| Pedido | Qué |
|---|---|
| Una fogata, una antorcha, una vela, una mecha | `Line`, con `faces` en `Upright` |
| Un aro o un portal de fuego, una carga que se llena | `Ring`; en la interfaz, `Flames2D` |
| Un título, un logo, runas, un cartel | `Image` |
| Un enemigo, un barril o una espada en llamas | `Bodies` |
| Un tajo o un látigo de fuego | StrokeKit (`fire_whip`) |
| Una explosión, una bola de fuego, humo | Partículas (`godot-juicy`) |
| Aire caliente sin llamas | `ScreenWarp3D` (FilterKit) |

## Árbol

```
Campfire (Node3D)
├── Logs (MeshInstance3D …)
├── Flames3D                 # shape: Line; light → Light
├── Light (OmniLight3D)
└── Sparks (GPUParticles3D)
```

```
Enemy (CharacterBody3D)
├── Visual/Skeleton3D/…      # sus mallas
└── OnFire (Flames3D)        # shape: Bodies, burning: false, lit: 0
```

```gdscript
func catch_fire() -> void:
	_on_fire.lit = 0.0
	_on_fire.burning = true
	create_tween().tween_property(_on_fire, "lit", 1.0, 2.0)
```

Arrancá desde `addons/fire_kit/examples/minimal/minimal.tscn` (fogata, aro, muñeco) o `examples/minimal_2d/minimal_2d.tscn`.

## Listo cuando

- Ningún fuego muestra avisos, y el editor lo muestra ardiendo al abrir la escena.
- Se ve bien desde la cámara del juego, de cerca y de lejos, y en movimiento.
- Apagado no queda nada: ni una llama, ni su luz.
