# <img src="icons/jiggle_kit.svg" width="32" height="32" alt=""> JiggleKit

Mallas blandas que reaccionan a cómo se mueven: cuando un personaje corre, salta, gira o cae, el sombrero se queda atrás, se pasa y se acomoda, las orejas se bambolean, la panza rebota; una gelatina tiembla cuando la tocan. JiggleKit lo hace sin huesos y sin cuerpos de física:

- **`Jiggle3D`** (Node3D): va arriba de las mallas (o al lado). Arma una grilla chica de partículas sobre su caja (hasta 64), cada una persigue su lugar con un resorte, y dobla las mallas en su shader. Un lado queda quieto (`held_side`: la banda de un sombrero, la raíz de una oreja).
- **`JiggleSphere3D`** (Node3D): una bola donde la parte blanda nunca entra: una cabeza bajo un sombrero, un cuerpo bajo una panza.
- **`JiggleProfile`** (Resource): cómo se mueve (qué tan firme, qué tan blando, qué tan pesado). `presets/` trae un sombrero, una gelatina, una oreja y una panza.
- **`JiggleLattice`** (RefCounted): la matemática, como datos puros.
- **`jiggle.gdshaderinc`**: el doblez, para cualquier shader spatial tuyo (un include, una llamada); **`jiggle_standard.gdshader`** es un material listo con él.

Anda en Compatibility, Forward+ y Mobile, y en un build web (WebGL 2). Cada Jiggle3D cuesta unas decenas de partículas en la CPU por frame; uno oculto, o uno quieto (duerme hasta que se mueve), casi nada. Sin autoload, sin red.

## Qué hace Godot y qué agrega el kit

| | Godot 4.7 | JiggleKit |
|---|---|---|
| `SoftBody3D` | Un cuerpo blando de física: el servidor de física simula cada vértice, choca con el mundo, necesita una malla cerrada y no sigue a un padre animado como un sombrero puesto | Una grilla de 8 a 64 partículas que sigue a su padre; la malla se dobla en su vertex shader, cualquier malla |
| `SpringBoneSimulator3D` (4.4+) | Huesos con resorte: necesita un esqueleto con huesos a lo largo de la parte blanda | Sin esqueleto: un sombrero, un prop o una gelatina sin huesos |
| Tweens / AnimationPlayer | Un temblor hecho a mano, igual cada vez | Una reacción al movimiento real: velocidad, giros, caídas, golpes |

## Instalar

```bash
./install.sh --addon /path/to/godot-project jiggle_kit
```

Habilitá el plugin **JiggleKit**: suma `Jiggle3D` y `JiggleSphere3D` a Crear nodo y dibuja su grilla y su bola en la vista 3D.

## En 3 pasos

1. Agregá un `Jiggle3D` arriba de las mallas blandas (o al lado, en `meshes`). Elegí su `held_side`: BOTTOM para un sombrero o una gelatina en el piso, TOP para una oreja o una lámpara que cuelga. Arrastrá un preset a `profile` (`addons/jiggle_kit/presets/`).
2. Dale a esas mallas el shader del kit: un `ShaderMaterial` con `jiggle_standard.gdshader`, o tu propio shader con el include (abajo).
3. Corré: sigue a su padre solo. Para un golpe, `push()`; después de un teletransporte, `reset()`. Para un sombrero en una cabeza, agregá un `JiggleSphere3D` bajo la cabeza (**Fit to parent mesh**) y ponelo en los `colliders` del sombrero.

```
Head (MeshInstance3D)
├── HeadBall (JiggleSphere3D)        # Fit to parent mesh, y después un poco más grande
└── Hat (Jiggle3D)                   # profile = presets/hat.tres; colliders = [HeadBall]
    ├── Crown (MeshInstance3D)       # ShaderMaterial: jiggle_standard.gdshader
    └── Stem (MeshInstance3D)
```

```gdscript
func _on_hit(at: Vector3, direction: Vector3) -> void:
	%Hat.push(direction * 2.0, at)       # tiembla donde lo golpearon


func _on_respawned() -> void:
	%Hat.reset()                          # quieto donde está ahora
```

En el editor, seleccioná un `Jiggle3D` y apretá **Wobble** en el inspector: se sacude unos segundos como lo haría en el juego, y mientras tanto podés arrastrar a su padre. No se guarda nada. Cambiá los números del profile y apretalo de nuevo.

## Tu propio shader

Cualquier shader spatial se dobla con dos líneas:

```glsl
shader_type spatial;
#include "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"

void vertex() {
	jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL);
	// ... el resto de tu vertex()
}
```

Desde un `StandardMaterial3D`: en el inspector, el menú del material → **Convert to ShaderMaterial**, y después el include arriba y la llamada primero en `vertex()`. Los uniforms `jiggle_*` los escribe el Jiggle3D; dejalos en sus valores por defecto (la malla como se modeló). Para una tela fina que se ve de los dos lados, agregá `render_mode cull_disabled`. Un contorno en el `next_pass` del material también se dobla cuando su shader tiene el include.

## Ejemplo mínimo

`examples/minimal/minimal.tscn` (la escena principal del lab, F5): un caminante cruza de un lado al otro, salta al llegar y se da vuelta. Su sombrero (sostenido abajo, fuera de la cabeza gracias a un `JiggleSphere3D`) y sus orejas que cuelgan (sostenidas arriba, una grilla de 2 × 4 × 2) se quedan atrás, se pasan y se acomodan; cada caída sacude la gelatina del piso con `push()`, y un clic toca la gelatina donde pega. `minimal.gd` solo mueve al caminante y llama a `push`.

## Cómo se mueve

- **La grilla.** `particles_per_axis` (3 × 3 × 3 por defecto; de 2 a 8 por eje, 64 en total) sobre la caja de las mallas: y va del lado sostenido al lejano, x y z de costado. `margin_m` es aire a los costados, en el espacio propio del Jiggle3D (nada en el lado sostenido ni en el lejano). El lado sostenido es la capa de abajo de la grilla; la grilla se gira para que esa capa mire a `held_side`.
- **Resortes.** Cada partícula persigue su lugar (donde estaría si fuera rígida) con un resorte: la capa sostenida a `held_hz`, el resto a `soft_hz`, y la punta (el medio del lado lejano) a `tip_hz`. Las vecinas tiran unas de otras (`shape_hz`), así se dobla como una sola pieza; su amortiguación actúa solo sobre cómo se mueven respecto de sus lugares, así un giro rígido no la retuerce. La gravedad y el arrastre del aire pesan más cuanto más lejos está una partícula del lado sostenido; ninguna se aleja más de `max_offset_m`, y una que llega pierde la velocidad que la llevó ahí. La gravedad y el tope están en el mundo (m/s², m), con cualquier escala.
- **Pasos.** Avanza en pasos fijos de 1 / `step_hz` segundos, más por segundo cuando un `shape_hz` firme los necesita (hasta `max_steps_per_frame` por frame; pasado eso, ese frame corre más corto: cámara lenta, nunca inestable, y el nodo avisa cuando a 60 fps necesitaría más). Lo que sobra de un frame pasa al siguiente, así el mismo movimiento da el mismo resultado a 30, 60, 144 o 240 fps. El resorte propio de cada partícula se resuelve de forma implícita, así que cualquier `held_hz` es estable. El largo del paso es parte de cómo se siente: si cambiás `step_hz`, volvé a ajustar.
- **Esferas.** Una partícula vuelve a salir de cada `JiggleSphere3D` (4 como mucho) y pierde la velocidad que la metió. Una que descansa adentro de una bola (la banda de un sombrero alrededor de la cabeza) puede quedar tan adentro como descansa, no más. El shader hace lo mismo por vértice.
- **El doblez.** Los desplazamientos de las partículas van a los materiales de las mallas (solo cuando cambiaron); cada vértice se mueve con la mezcla trilineal de las ocho partículas que lo rodean, y su normal y sus tangentes giran con el doblez. Las sombras también se doblan. La caja de cada malla crece `max_offset_m` (`extra_cull_margin`, según la escala de la malla), así una parte doblada no desaparece en el borde de la pantalla.
- **Copias.** Cada Jiggle3D dobla su propia copia de cada material que tiene el shader del kit (un override de superficie, o su `material_override`, con los materiales `next_pass` que también lo tienen), hecha una vez en `_ready`: dos personajes con el mismo sombrero no se doblan entre sí. Un material sin el shader queda como está. `Jiggle3D.own_material(mesh)` le da al juego esa misma copia (para teñirla), antes o después de `_ready`. Una malla que suelta (`rebuild()` sin ella, o el Jiggle3D liberado) vuelve a dibujarse como se modeló, con su margen de culling de antes.
- **Oculto** (el nodo, un padre o todas sus mallas), no da pasos y vuelve a arrancar quieto cuando se muestra. **Quieto** y calmado, duerme hasta que se mueve, lo empujan, se mueve una esfera o cambia su profile. **De vuelta en un árbol** (un pool, otro padre), arranca quieto. **Con escala cero** (aparece creciendo desde 0), espera hasta tener tamaño.

## Los números (`JiggleProfile`)

| | Qué hace | Sombrero | Gelatina | Oreja | Panza |
|---|---|---|---|---|---|
| `held_hz`, `held_damping` | Qué tan firme queda el lado sostenido (1 = sin pasarse) | 12, 1 | 9, 0.8 | 14, 1 | 10, 0.9 |
| `soft_hz`, `tip_hz` | Qué tan blando es el resto, y su punta: más bajo = más lento, más amplio | 1.8, 1.5 | 2.6, 2.2 | 3.2, 2.4 | 4, 3.5 |
| `soft_damping` | Qué tan rápido se calma la parte blanda (más bajo = más vaivenes) | 0.3 | 0.1 | 0.22 | 0.18 |
| `shape_hz`, `shape_damping` | Cuánto se dobla como una sola pieza | 2.5, 0.15 | 3.5, 0.08 | 4, 0.2 | 5, 0.2 |
| `gravity_m_s2` | Cuánto se cae o cuelga | 2 | 0.5 | 3 | 1 |
| `air_drag_per_s` | Cuánto se tira para atrás a velocidad | 0.8 | 0.2 | 1.2 | 0.3 |
| `max_offset_m` | Lo más lejos que se va una parte | 0.3 | 0.25 | 0.2 | 0.08 |

Un cambio se ve al instante, también mientras se mueve. Varios Jiggle3D pueden compartir un profile. Los valores por defecto son el sombrero (`presets/hat.tres` no guarda ninguno propio).

## API

### `Jiggle3D` (Node3D)

| | |
|---|---|
| `profile: JiggleProfile` | Cómo se mueve (vacío: los valores por defecto, un sombrero) |
| `meshes: Array[MeshInstance3D]` | Las mallas que se doblan; vacío: cada MeshInstance3D debajo |
| `held_side` | `BOTTOM`, `TOP`, `BACK`, `FRONT`, `LEFT`, `RIGHT` (en sus propios ejes; el frente de Godot es -Z) |
| `colliders: Array[JiggleSphere3D]` | Bolas donde nunca entra (4 como mucho) |
| Lattice: `particles_per_axis` (3, 3, 3: de costado, desde el lado sostenido, de costado), `margin_m` (0.04, su propio espacio), `step_hz` (120), `max_steps_per_frame` (8) | |
| `lattice: JiggleLattice` | Las partículas: sus posiciones, desplazamientos, velocidad |
| `push(velocity_m_s, at = Vector3.INF, reach_m = 0.25)` | Suma velocidad (mundo): sin `at`, a todas, más cuanto más lejos del lado sostenido; con `at`, a las partículas a menos de `reach_m` de ese punto. Justo después de `reset()`, espera al paso siguiente |
| `reset()` | Quieto al instante (un teletransporte, un respawn) |
| `rebuild()` | Vuelve a armar la grilla después de cambiar `meshes`, `held_side` o los números de la grilla en el juego; una malla que ya no está en la lista se dibuja como se modeló |
| `lattice_to_world() -> Transform3D`, `mesh_list()`, `rest_box() -> AABB` | Dónde está la grilla (en el mundo, interpolada), qué dobla (no las mallas bajo otro Jiggle3D), la caja que ocupa (espacio de la grilla) |
| `static own_material(mesh, surface = 0) -> ShaderMaterial` | La copia con la que se dibuja esta malla, hecha una vez; la que dobla un Jiggle3D |
| `static uses_jiggle(material) -> bool` | Si el shader de un material tiene los uniforms del kit |
| `static held_basis(side) -> Basis` | El giro de los ejes de la grilla a los del nodo |
| Editor | La grilla dibujada (la capa sostenida en naranja), de nuevo en cada selección; avisos: sin malla, una malla sin el shader del kit, una malla con esqueleto, una malla que también dobla otro Jiggle3D, mallas planas, una escala despareja, una forma demasiado firme para seguirle el paso a 60 fps, demasiadas partículas, un collider vacío. Botón **Wobble** (una grilla nueva lo frena) |

### `JiggleSphere3D` (Node3D)

`radius_m` (escala con el nodo), `world_center()`, `world_radius()`, `fit_to(mesh) -> bool`, `static fit_of(mesh) -> Array` (`[center, radius]` en el mundo), `static mean_scale(basis)`. Botón **Fit to parent mesh** (un paso del historial).

### `JiggleLattice` (RefCounted)

`profile`, `step_hz`, `max_steps_per_frame`; `build(box, dims) -> bool`, `static dims_ok(dims)`, `step(delta, to_world)`, `reset()`, `is_started()`, `is_sleeping()`, `wake()`, `push(velocity, at, reach)`, `set_spheres(centers, radii)` (mundo), `offsets() -> PackedVector3Array` (espacio de la grilla), `position_of(i)` (mundo, como se dibuja), `rest_of(i)`, `height_of(i)` (0 sostenida, 1 lado lejano), `index(x, y, z)`, `count()`, `dims()`, `box()`, `max_speed()`, `needed_step_hz()`, `static stable_step_hz(profile, dims)`, `static most_neighbours(dims)`. Constantes `MAX_PARTICLES` (64), `MAX_PER_AXIS` (8), `MAX_SPHERES` (4), `DEFAULT_STEP_HZ` (120), `DEFAULT_MAX_STEPS` (8), `DEFAULT_REACH_M` (0.25).

### Shader

`jiggle.gdshaderinc`: `jiggle_bend(inout vertex, inout normal, inout tangent, inout binormal)`; uniforms `jiggle_mesh_to_lattice`, `jiggle_lattice_to_mesh`, `jiggle_min`, `jiggle_size`, `jiggle_dims`, `jiggle_offsets[64]`, `jiggle_spheres[4]`, `jiggle_sphere_count`. `jiggle_standard.gdshader`: `albedo_color`, `albedo_texture`, `roughness`, `metallic`, `normal_texture`, `normal_strength`, `uv_scale`.

## Querés → escribís

| Querés | Escribís |
|---|---|
| Un sombrero que se queda atrás y se acomoda en un personaje que corre | `Jiggle3D` arriba de las mallas del sombrero, `presets/hat.tres`, un `JiggleSphere3D` para la cabeza en `colliders` |
| Orejas caídas, una cola, una lámpara que cuelga | `held_side = TOP`, más partículas desde el lado sostenido hasta la punta (`2, 4, 2`) |
| Una gelatina, un slime, un flan | `presets/jelly.tres` sobre una malla bien subdividida |
| Una panza o una mochila que rebota | `held_side = BACK` (contra el cuerpo), `presets/belly.tres` |
| Que tiemble cuando lo golpean | `push(direction * speed, hit_point)` |
| Que una caída lo sacuda | `push(Vector3.UP * speed)` (o hacia abajo) |
| Que no salte después de un teletransporte | `reset()` |
| Teñir el mismo material que dobla | `Jiggle3D.own_material(mesh).set_shader_parameter(...)` |
| Tu propio aspecto | Tu shader con el include y `jiggle_bend()` |
| Más firme o más blando | Otro profile, o sus números (un cambio se ve al instante) |

## Consejos

- **Suficientes vértices.** El doblez mueve vértices: una caja sin subdivisiones se dobla solo en sus esquinas. Subdividí lo blando (un `BoxMesh` con `subdivide_*`, una esfera con anillos).
- **Para mallas rígidas que van en un hueso o en un nodo.** Un sombrero en una cabeza, una oreja, un prop, una gelatina. Una malla con skinning se dobla en su pose de skinning, que la grilla no conoce: dejá la parte blanda como una malla aparte, enganchada con un `BoneAttachment3D`.
- **Las mallas se mueven con el Jiggle3D.** Sus hijas, o hermanas bajo el mismo padre. Escalalo igual en todos los ejes.
- **Movimiento en ticks de física.** Si el personaje se mueve en `_physics_process` y la pantalla va más rápido, activá la interpolación de física (Project Settings → Physics → Common) para que la grilla siga un camino suave.
- **Más blando no siempre es mejor.** Un `tip_hz` bajo con poco amortiguamiento tiembla un buen rato; un `max_offset_m` alto deja que un giro rápido pliegue la malla sobre sí misma. Arrancá desde un preset.
- **Muchos.** Cada Jiggle3D que se mueve da pasos con 8 a 64 partículas por frame en GDScript: decenas andan bien; uno quieto duerme; para una multitud, ocultá los lejanos (uno oculto no cuesta nada).
- **Un servidor dedicado** no dibuja nada: dejá el Jiggle3D fuera de su escena, u ocultalo.

## Tests

```bash
godot --headless --path jigglekit_lab --import
godot --headless --path jigglekit_lab --script res://addons/jiggle_kit/tests/jiggle_test_runner.gd
```

`JIGGLEKIT TESTS PASS (n)`. En el editor de verdad: `godot --headless --editor --path jigglekit_lab -- --jigglekit-editor-check`. Con ventana: `godot --path jigglekit_lab --script res://probe/shot.gd -- <carpeta>` guarda capturas del ejemplo.
