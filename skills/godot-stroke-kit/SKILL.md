---
name: godot-stroke-kit
description: >-
  Tajos, zarpazos, espadazos, estelas y formas que brillan o rasgan la pantalla; 2D y 3D, web
  incluida. Addon StrokeKit: un Stroke3D o Stroke2D dibuja una línea (con las manijas de Godot,
  entre dos lugares o detrás de un arma o un hueso) con un StrokeStyle: tajos, relleno, borde de
  brasa, aire que se deforma con los colores partidos, onda del golpe y ritmo; ocho estilos listos
  y vista previa en el editor. Usar para un slash, garras, un corte en la pantalla, una medialuna,
  un látigo de fuego, un círculo mágico, una pincelada, una grieta, una ráfaga, un trail con efecto
  o /add-stroke. No trae partículas, sonido, temblor de cámara ni daño (godot-juicy). Aire caliente
  o un portal: FilterKit. La onda sola de una explosión: PostKit.
---

# Godot — trazos con efectos (StrokeKit)

Addon `addons/stroke_kit/` en el proyecto del **juego**. Referencia: `addons/stroke_kit/README.md`.

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project stroke_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá el plugin **StrokeKit** (solo para los botones de formas). Pedido acotado: `/add-stroke`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **No escribas un shader para un tajo.** Un efecto nuevo es un `StrokeStyle` nuevo: copiá el más parecido de `addons/stroke_kit/styles/` a las carpetas del juego y movele los valores. Nunca edites los del kit en su lugar.
- **Elegí de dónde sale la línea.** Un golpe que va de un lugar a otro: `play_between(from, to)`. Un arma que se ve: `follows` en su punta y `tracing` prendido por la animación. Una forma fija: las manijas. Si el camino real de la mano sale quebrado o pasa por detrás de la cámara, usá `play_between()` con dos puntos elegidos: se ve mejor que el camino exacto.
- **Elegí dónde se dibuja.** `Picture` deforma todo lo que se ve y nada lo tapa: un golpe en primera persona, un zarpazo en la pantalla. `World`, si las paredes lo tienen que tapar: la espada de un personaje en tercera persona. En la web, `World` no deforma.
- **El ritmo primero.** Antes de tocar colores, ajustá `arrive_time`, `stick_time` y `follow_time` contra la animación. Un golpe llega, se clava y recién ahí se abre.
- **Que enriquezca sin tapar.** Tajos finos (`thickness` baja), y que el trabajo lo haga el aire: `air_drag`, `air_slip`, `air_fringe`. Un relleno liso y ancho que cruza toda la pantalla tapa la escena.
- **Solo presentación.** El daño no espera al trazo: el juego decide el golpe y llama a `play()`. La señal `struck` sirve para el sonido, el temblor y las partículas (skill [godot-juicy](../godot-juicy/SKILL.md)); que el cuerpo lo acuse, [godot-impact-direction](../godot-impact-direction/SKILL.md); el ataque entero, con su aviso y lo que queda, [godot-vfx-direction](../godot-vfx-direction/SKILL.md). En multijugador, cada máquina dibuja el suyo.
- **Un `width` por nodo, el resto en el estilo.** Los largos del estilo se miden en anchos: si queda grande o chico, tocá `width`, no los valores uno por uno.
- **El mismo golpe muchas veces:** `pattern += 1` antes de cada `play()`.
- **Con ritmo propio** (la mano se clava en la pieza hasta que el jugador suelta): `place_between()`, `run.open()`, `run.head` en cada frame, `run.strike()` y `run.close()`.
- **En un teléfono**, preferí estilos sin aire: no leen la imagen. El primer trazo compila su shader: con WarmupKit, precalentalo.

## Cuál uso

| Pedido | Qué |
|---|---|
| Una estela simple de color, sin deformar nada | `TrailFx` de `godot-juicy`: más barata |
| Un tajo, garras, una medialuna, una pincelada | StrokeKit |
| Aire caliente o un portal alrededor de algo quieto | `ScreenWarp3D` (FilterKit) |
| Solo el anillo de una explosión | PostKit |
| La sangre que deja el tajo | SpillKit |
| Algo que queda ardiendo: un cuerpo, un aro, una fogata | FireKit |

## Árbol

```
Enemy (CharacterBody3D)
├── Visual/…/Hand (BoneAttachment3D)
├── Claw (Stroke3D)                   # style: claw propio del juego; play_between() al pegar
└── AnimationPlayer
```

```
Player
├── Arm/Sword/Tip (Marker3D)
├── Slash (Stroke3D)                  # follows = Tip; draws_on World
└── AnimationPlayer                   # "attack": claves en Slash:tracing
```

Arrancá desde `addons/stroke_kit/examples/minimal/minimal.tscn` (arrastrar da un tajo), `examples/blade/blade.tscn` (una espada) o `examples/minimal_2d/minimal_2d.tscn`.

## Listo cuando

- Ningún trazo muestra avisos, y el editor lo dibuja al abrir la escena.
- Se ve bien a velocidad normal y con el hit-stop del juego.
- Al terminar no queda nada en pantalla, y con `World` una pared lo tapa.
