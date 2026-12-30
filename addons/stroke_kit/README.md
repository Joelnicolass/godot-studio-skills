# <img src="icons/stroke_kit.svg" width="32" height="32" alt=""> StrokeKit

Tajos, zarpazos, estelas y formas que brillan, sin escribir un shader por cada uno. Dibujás una línea, elegís un estilo y la reproducís. El trazo puede tener borde de brasa, deformar la imagen de atrás, partirle los colores y largar una onda donde pega.

StrokeKit **no tiene** daño, sonido, temblor de cámara, partículas, red ni autoload: avisa con señales cuándo pega y cuándo termina.

## Instalar

```bash
./install.sh --addon /path/to/godot-project stroke_kit
```

Habilitá el plugin **StrokeKit** para tener los botones de formas en el inspector. Los nodos y la vista previa andan sin él.

## En 3 pasos

1. Agregá un `Stroke3D` (o un `Stroke2D`). Ya trae un arco: movele las manijas, es un `Path3D` común.
2. Arrastrá un estilo de `addons/stroke_kit/styles/` a `style`. El editor lo muestra mientras dibujás.
3. En el juego:

```gdscript
$Stroke3D.play()
```

Probalo con el botón **Play** del inspector, o recorrelo a mano con `preview_at`.

## De dónde sale la línea

- **Dibujada.** Las manijas de `curve`. Los botones **Arc**, **S**, **Zigzag** y **Circle**, arriba en el inspector, la cambian por esa forma. Una línea que termina donde empieza no tiene puntas: un círculo mágico, un aro de fuego.
- **De un lugar a otro.** Estira lo que dibujaste, de frente a la cámara. Se queda ahí aunque el nodo se mueva:

```gdscript
$Stroke3D.play_between(claw.global_position, target.global_position)
```

- **Detrás de algo que se mueve.** Poné en `follows` la punta de la espada, un `BoneAttachment3D` o una bala. Prendé y apagá `tracing` desde la animación del ataque; `play()` lo hace solo, por lo que dura el estilo. `trace_time` dice cuánto camino conserva.

En un `Stroke3D`, dibujá sobre el plano XY del nodo: ese es el lado que `play_between()` pone de frente a la cámara.

## Dónde se dibuja

| `draws_on` | Qué deforma | Qué lo tapa |
|---|---|---|
| `Picture` | Todo lo que se ve: también fuego, vidrio, manos y partículas | Nada. Va en su propia capa (`layer`, -1: debajo del HUD) |
| `World` | Solo lo opaco. Lo transparente que quede detrás de la zona deformada desaparece mientras dura | Las paredes y los cuerpos |

En Compatibility (la web), un trazo en `World` no deforma nada: se ven su relleno y su borde. Con pantalla dividida usá `World`: `Picture` se dibuja solo en la vista donde está el nodo.

Un `Stroke2D` se dibuja en su lugar entre los demás nodos y deforma lo que tiene debajo. Para atenuarlo usá `strength`, no `modulate`.

## Los estilos

| Archivo | Qué es |
|---|---|
| `claw` | Cuatro garras negras con borde de brasa; la imagen queda en tiras y sale una onda |
| `blade` | Un espadazo claro, con estela |
| `crescent` | Una medialuna de color pleno que se deshace |
| `fire_whip` | Un látigo de fuego |
| `magic_circle` | Tres líneas de luz. Queda abierto hasta `close()`; dibujalo sobre un círculo |
| `ink` | Una pincelada |
| `ice_crack` | Grietas que se cruzan |
| `gust` | Una ráfaga: casi solo aire |

## Tu propio efecto

Duplicá el estilo más parecido, guardalo en las carpetas del juego y movele los valores. Todos los largos se miden en anchos del trazo (`width` en el nodo): el mismo estilo sirve para un cuchillo y para un gigante. Lo que está en 0, o vacío, no se dibuja y no cuesta.

| Grupo | Valores |
|---|---|
| **Shape** | `cuts` (cuántos tajos), `thickness`, `uneven`, `profile` (qué tan gruesa es a lo largo), `lean` (una medialuna), `ragged` y `ragged_size` (mordidas), `wander`, `wander_size` y `wander_sharp` (ondas o grietas) |
| **Fill** | `fill` (de un lado al otro del tajo), `fill_light` (0 tapa, 1 suma luz), `fill_energy`, `streaks` y `streak_length` (pelos de pincel o de viento), `tail_fade` |
| **Edge** | `edge` (de la luz más débil a la más caliente), `edge_energy`, `edge_width`, `edge_glow` y `edge_glow_size`, `edge_flicker`, `edge_side` (un lado solo) |
| **Air** | `air_reach`, `air_drag` (la imagen se va con el trazo), `air_boil` (hierve), `air_slip` (tiras corridas), `air_part` (se abre), `air_smear` y `air_fringe` (se estira y parte los colores) |
| **Wave** | `wave_push`, `wave_reach`, `wave_time` |
| **Beat** | `arrive_time` y `arrive_ease`, `hit_at`, `stick_time`, `follow_time`, `stay_time` o `stays_open`, `close_time`, `close_from_tail`, `dissolve`, `flow`, `real_time` |

**El ritmo vende el golpe más que el dibujo.** El trazo llega hasta `hit_at`, se clava un instante (`stick_time`), y recién ahí termina de abrirse y larga la onda. Va en segundos reales: un hit-stop con `Engine.time_scale` no lo frena, salvo que apagues `real_time`.

**Un efecto más grande** son varios trazos en una escena, cada uno con su estilo, y un `AnimationPlayer` que llama a `play()`.

**Que no se repita:** cambiá `pattern` en cada golpe y las mordidas y las brasas salen distintas.

## Llevarlo a mano

Si el golpe tiene su propio ritmo, movelo vos con `run`:

```gdscript
stroke.place_between(from, to)
stroke.run.open()         # el aire empieza a tirar
stroke.run.head = 0.6     # hasta dónde llegó, de 0 a 1; en cada frame
stroke.run.strike()       # pegó: sale la onda desde ahí
stroke.run.close()        # se cierra solo
```

## Cuánto cuesta

Quieto, nada. Medido en un M4 a 1600 × 900, en Forward+ y sobre la imagen, con trazos de media pantalla de largo: `ink` 0,1 ms, `magic_circle` 0,2, `claw` y `crescent` 0,4, `ice_crack` 0,5, y `blade`, `fire_whip` y `gust` 0,7. En Compatibility, lo mismo. En el mundo, hasta 1 ms. El script, 0,04 ms por trazo. Falta medirlo en un teléfono.

- Se paga la superficie: un trazo más angosto o más lejano cuesta menos.
- Un estilo sin nada en **Air** ni en **Wave** no lee la imagen, que es lo más caro en un teléfono.
- La primera vez que se dibuja, Godot compila su shader. Si el juego se traba en el primer golpe, dibujá uno detrás de la pantalla de carga.

## Límites

- La línea tiene hasta 64 puntos. Una curva más larga se simplifica.
- En el inspector del estilo, el lado izquierdo es el de afuera de un arco dibujado de izquierda a derecha (`fill`, `lean`, `edge_side`). Si lo dibujás al revés, se dan vuelta.
- Lo que está delante de la cámara a menos de 5 cm se corta.

## API

| `Stroke3D` / `Stroke2D` | |
|---|---|
| `style`, `width`, `strength`, `pattern`, `stays_behind` | Qué y cuánto. `stays_behind`: queda donde empezó aunque el nodo siga |
| `draws_on`, `layer` | Solo en `Stroke3D` |
| `autoplay`, `free_when_finished` | Para una escena que se agrega por cada golpe |
| `follows`, `trace_time`, `tracing` | La línea la dibuja otra cosa |
| `play()`, `play_between(from, to)`, `close()` | |
| `place_between(from, to)`, `run` | Para llevarlo a mano |
| Señales `struck`, `finished` | Cuándo pega, cuándo no queda nada |

`StrokeRun` (`run`): `play()`, `open()`, `strike()`, `close()`, `stop()`, `step(delta)`, `seek(at)`, `is_on()`, `is_closing()`, `head`, `closed`, `air`. `StrokeShapes`: `arc()`, `circle()`, `ess()`, `zigzag()` y `flat()`, que pasa una a 2D. `StrokeStyle`: `beat_time()`, `hit_time()`, `open_time()`, `reach()`, `bends()`, `draws()`.

## Ejemplos

- `examples/minimal/minimal.tscn`: arrastrá para dar un tajo; ← / → cambian el estilo, W lo pone en el mundo, T frena el juego, C abre un círculo en el piso.
- `examples/blade/blade.tscn`: una espada cuya punta dibuja su tajo; la animación prende `tracing`.
- `examples/minimal_2d/minimal_2d.tscn`: tajos en 2D y una pelota con estela.

## Tests

```bash
godot --headless --path <project> --script res://addons/stroke_kit/tests/stroke_test_runner.gd
```

`STROKEKIT TESTS PASS (n)`. Los chequeos con ventana (píxeles y editor) están en `strokekit_lab/`.
