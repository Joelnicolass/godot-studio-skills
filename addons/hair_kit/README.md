# <img src="icons/hair_kit.svg" width="32" height="32" alt=""> HairKit

Pelo y pelaje para Godot 4, y las herramientas para hacerlos, que suelen ser la parte difícil. Los juegos dibujan el pelo con **cards**: unos cientos de tiras puestas en capas sobre una cabeza, cada una pintada con muchos pelos por una textura. HairKit hace cada pieza de eso:

- **Pelos** (`HairStrandKind`, `HairStrands`): la textura que muestra una card, pintada con unos pocos números (cuántos pelos, qué tan gruesos, lacios, ondulados, rulos, crespos, en mechones, una trenza, cejas, pestañas, barba de días) y horneada en el editor en un atlas y su flujo. `presets/` trae 13 tipos y 5 atlas.
- **Cards**: `HairCardMesh` hace una en Godot (plana, doblada, un tubo, cruzada; curvada, torcida, enrulada); el script de Blender del kit (`blender/hair_cards.py`) pone una cabeza entera de cards sobre cualquier personaje (lacio, un bob, flequillo, una cola de caballo, un afro, una trenza, cejas y pestañas) con los huesos que las balancean, y exporta un `.glb`.
- **Shaders** que no necesitan ordenar, en todos los renderers y en la web: `hair_cards` (Kajiya-Kay, como iluminan el pelo los juegos), `hair_physical` (pelo real: el color sale de la melanina, la luz de los tres lóbulos de Marschner), `hair_toon` (sombreado cel, un anillo de ángel, un borde de luz) con su contorno, versiones de borde suave para cejas y pestañas, y `hair_fur_shell`. Sus piezas están en `hair.gdshaderinc` para tus propios shaders. `presets/materials/` trae 26 looks y el contorno toon.
- **Mechones** (`HairLocks3D`): pelo que se balancea con los spring bones de Godot. Encuentra cada mechón del esqueleto por el nombre, le da a cada uno sus propios números, los mantiene fuera de la cabeza y de los hombros, y les sopla viento con ráfagas.
- **Pelaje** (`HairShells3D`): pelo corto que se para sobre cualquier malla con UVs, con esqueleto o sin él: un pelaje de animal, barba de días, terciopelo, una alfombra.

No cubre 2D: es para personajes 3D. Sin autoload, sin red.

## Qué hace Godot y qué agrega el kit

| | Godot 4.8 | HairKit |
|---|---|---|
| `StandardMaterial3D`, Alpha Scissor o Alpha Hash, Anisotropy | Una card muestra tu propia textura: un borde duro o con ruido, pelos finos que se desvanecen con la distancia (la 4.8 puede conservar su cobertura al importar la textura), un solo brillo estirado | Pelos pintados por vos; un borde quieto sin TAA que se vuelve suave con TAA; la cobertura se mantiene lejos; dos brillos a lo largo de los pelos, o los tres lóbulos del pelo real; el color de la melanina |
| Alpha Blend | Cards ordenadas por malla, no por card: una cabeza de pelo que parpadea | Bordes con tramado o cortados, sólidos para el depth buffer y las sombras; un borde suave solo para las pocas cards de cerca (cejas, pestañas, un flequillo) |
| `SpringBoneSimulator3D` | Balancea las cadenas que armás a mano, un setting cada una, todas iguales | Encuentra cada mechón por el nombre de sus huesos, un setting cada uno con unos pocos números, cada mechón un poco distinto, viento con ráfagas, `shake()` |
| Pelo en un programa de modelado | Poner cientos de cards a mano, pesarlas, pintar su textura | Un script que las pone sobre cualquier cabeza, con los huesos; las texturas horneadas en Godot |
| — | Sin pelaje | `HairShells3D`: capas sobre cualquier malla con UVs, con su esqueleto, en un draw call |
| — | Sin pelo toon | `hair_toon` + su contorno |

## Instalar

```bash
./install.sh --addon /path/to/godot-project hair_kit
```

Habilitá el plugin **HairKit**: al seleccionar un HairLocks3D vuelve a encontrar sus mechones (su inspector deja fuera los settings que arma) y al seleccionar un HairShells3D vuelve a hacer sus copias. Los recursos, los nodos y sus botones (**Bake**, **Shake**, **Find locks**) andan sin él. El script de Blender es `addons/hair_kit/blender/hair_cards.py` (Blender 4.2 o más nuevo); Godot lo ignora.

## En 3 pasos

1. **Cards sobre una cabeza.** Corré el script de Blender sobre tu personaje (ver [El script de Blender](#el-script-de-blender)): agrega las mallas `Hair`, `Brows`, `Lashes` (y `Braid`) y los huesos `Hair00.0`, `Hair00.1`…, y exporta un `.glb`. O poné tus propias cards desde cualquier programa (ver [Cards](#cards)), o unas pocas `HairCardMesh` en Godot.
2. **Un material.** Abrí la escena importada (Hijos editables, o una escena heredada) y arrastrá uno de `presets/materials/` al **Material Override** de la malla `Hair`: `cards_*`, `physical_*` o `toon_*`. Las cejas y las pestañas llevan uno suave (`cards_soft_face`, `physical_soft_face`, `toon_face`). Para ajustarlo, hacelo tuyo primero (en su menú: **Make Unique**, después **Save As** un `.tres` de tu juego): un preset lo comparten todas las mallas que lo muestran.
3. **Que se mueva.** Agregá un `HairLocks3D` bajo el `Skeleton3D`: encuentra los mechones (`prefix` es `Hair`). Agregá nodos `SpringBoneCollisionSphere3D` o `Capsule3D` bajo él para la cabeza, el cuello y los hombros, cada uno con su `bone`. Corré el juego: el pelo se balancea cuando se mueve la cabeza.

Pelaje: agregá un `HairShells3D` bajo cualquier `MeshInstance3D` y elegí un material `fur_*`.

```
Personaje (el .glb, Hijos editables)
└── Rig
    └── Skeleton3D
        ├── Body
        ├── Hair            # Material Override: presets/materials/physical_brown.tres
        ├── Brows, Lashes   # Material Override: presets/materials/physical_soft_face.tres
        └── HairLocks3D     # prefix = "Hair"
            ├── Head (SpringBoneCollisionSphere3D, bone = Head)
            └── Neck (SpringBoneCollisionCapsule3D, bone = Neck)
```

```gdscript
@onready var _locks: HairLocks3D = %HairLocks3D
@onready var _hair: MeshInstance3D = %Hair


func _on_hit(strength: float) -> void:
	_locks.shake(strength)


func _on_wind_changed(wind: Vector3) -> void:
	_locks.wind = wind


# Teñir el pelo (un material physical): la misma melanina, otro color encima.
func dye(color: Color) -> void:
	(_hair.material_override as ShaderMaterial).set_shader_parameter(&"dye", color)
```

## Ejemplo mínimo

`examples/minimal/minimal.tscn` (la escena principal del lab, F5): un chibi con pelo largo, cejas y pestañas, todo puesto por el script de Blender (`chibi.glb`), con sus mechones fuera de la cabeza, el cuello, los brazos y el cuerpo. Mira alrededor solo; del 1 al 5 cambian su look (cards, physical castaño, rubio, entrecano, toon); un clic sacude el pelo, W sopla viento, T frena el mirar alrededor. `minimal.gd` solo gira la luz, mueve la cabeza y lee las teclas.

## Galería

`examples/gallery/gallery.tscn`: siete paradas; ← y → (o del 1 al 7) pasan de una a otra, un clic sacude, W sopla viento.

1. Un bob con flequillo, `cards_black`.
2. Una cola de caballo, `physical_ginger`, que se balancea desde su atadura.
3. Un afro, `physical_coily`, rígido (sin mechones).
4. Una trenza, `physical_braid`, en un tubo de cards a lo largo de una curva.
5. Pelo toon, `toon_cards`, sobre piel toon.
6. Pelaje: un osito (`HairShells3D` sobre el cuerpo con esqueleto del chibi), pelaje largo, barba de días y terciopelo sobre pelotas.
7. `HairCardMesh`: plana, doblada, un tubo, cruzada y enrulada, y una púa toon con su contorno.

Las cabezas son el mismo chibi, preparado para el script por `hairkit_lab/tools/chibi_prep.py`; `hairkit_lab/tools/make_examples.sh` arma cada `.glb` (la misma semilla da los mismos archivos). Los ejemplos son unos 5 MB de modelos: cuando tu juego ya tiene su propio pelo, borrá `addons/hair_kit/examples/` (nada más del kit los usa; sus tests saltean los suyos).

## Cards

Una card es una tira de quads, con la raíz en el cuero cabelludo y la punta libre. Lo que leen de ella los shaders del kit (el script de Blender y `HairCardMesh` escriben todo; las cards de cualquier otro programa necesitan lo mismo):

- **UV**: a lo ancho de la card, u dentro de una columna del atlas (los atlas del kit tienen 4: la columna c va de c/4 a (c+1)/4); a lo largo, v de la raíz (0) a la punta (1).
- **Tangentes** a lo ancho de la card (Godot las hace al importar si la malla tiene UVs y normales).
- **Color de vértice** (opcional, blanco si no hay): R un valor al azar por card (su tono y su brillo se desvían), G qué tan afuera está su capa (0 junto al cuero cabelludo, más oscura; 1 arriba).
- **Caras de los dos lados**: los shaders dibujan las dos caras (`cull_disabled`).

### El script de Blender

```bash
blender -b their.blend -P addons/hair_kit/blender/hair_cards.py -- --head Head --armature Rig --style lank,brows,lashes --out hair.glb
```

Qué necesita del `.blend`: el personaje en metros, Z arriba, la cara mirando hacia -Y (la vista de frente de Blender); una malla de cabeza (`--head`, el cuerpo entero sirve) con un grupo de vértices `Scalp` (el pelo crece donde su peso pasa de 0.5) y un armature (`--armature`) con un hueso de la cabeza (`--head-bone`, por defecto `Head`). Pone las cards en tres capas desde el cuero cabelludo hacia afuera, las mantiene fuera de la cabeza (y de `--colliders`, y arriba de `--floor`), las pesa a la cabeza y a cadenas de huesos que agrega (`Hair%02d.%d`: 24 mechones alrededor de la nuca y los costados para lacio y un bob, 6 en una cola de caballo, uno a lo largo de una trenza, ninguno en un afro), y exporta el rig, sus mallas y el pelo. Una segunda corrida reemplaza lo que hizo y no toca nada más. Cada corrida imprime las cards, triángulos, mechones, huesos y el tamaño de lo que hizo. El `.glb` no tiene animaciones ni shape keys: para conservar las tuyas, corrélo con `--save` y exportá el `.blend` guardado a tu manera (el pelo y sus huesos están ahí).

| Opción | Qué hace |
|---|---|
| `--style` | `lank`, `bob`, `bangs`, `ponytail`, `afro`, `braid`, `brows`, `lashes`, separados por comas (`bob,bangs,brows,lashes`) |
| `--length M` | lacio y afro: la card más larga; un bob: dónde se corta; una cola de caballo: su cola bajo la atadura. Por defecto: lo de cada estilo para el tamaño de la cabeza |
| `--cards N`, `--locks N`, `--lock-bones N` | Más o menos cards (una escala), mechones y huesos en cada uno |
| `--curve OBJ` | El camino de la trenza (una curva o una cadena de aristas); la punta más cerca de la cabeza es el comienzo |
| `--brows-curve OBJ`, `--lashes-curve OBJ` | Cejas y pestañas a lo largo de curvas (un spline cada una) en vez de los grupos `Brows` y `Lashes` |
| `--folded` | Cards dobladas por la mitad (más llenas de costado) |
| `--colliders A,B`, `--floor Z` | Más mallas donde se apoya el pelo (hombros, un cuello de ropa), un piso |
| `--seed N` | La misma semilla, el mismo archivo |
| `--out FILE.glb`, `--save` | Exportar; guardar el `.blend` |
| `--demo` | Un busto simple para probarlo, con todo lo que lee el script |

Los tamaños escalan con la cabeza (el tamaño del grupo `Scalp` contra un cráneo de 10 cm). Desde el editor de texto de Blender, Run Script usa el `CONFIG` del principio del archivo. `hairkit_lab/tools/chibi_prep.py` prepara una malla pelada para el script (un rig, el grupo `Scalp` a partir de una línea del pelo, ojos, las curvas de las cejas y las pestañas, el camino de una trenza): un punto de partida para tu propio personaje.

### `HairCardMesh`

Una card hecha en Godot, como `PrimitiveMesh`: en un `MeshInstance3D` se ve enseguida en el editor. `shape` (FLAT, FOLDED, TUBE, CROSS), `length_m`, `width_m`, `taper`, `segments`; cómo cae (`bend_deg`, `twist_deg`, `curl_turns`, `curl_radius_m`); qué columna del atlas (`atlas_columns`, `atlas_cell`); `card_seed` y `layer` para su color de vértice. Para un mechón de pelo toon, unas pocas cards en un objeto (una cola, un penacho, una borla), o para probar un material.

## Pelos

Un recurso `HairStrands` es un atlas de columnas una al lado de la otra, cada una pintada con un `HairStrandKind`. **Bake** en su inspector lo pinta y escribe dos PNG al lado:

- **strands**: R cuánto pelo cubre el píxel, G qué pelo (un valor al azar para su tono y su brillo), B qué tan adelante está: los canales de las cards de pelo de la mayoría de los motores;
- **flow**: hacia dónde van los pelos (R a lo ancho, G hacia abajo, 0.5 ninguno; B cuánto pelo), para que el brillo siga una onda, un rulo o una trenza.

Los números de un tipo están en píxeles de una columna de 128 de ancho y 1024 de alto, escalados al tamaño del atlas: `count`, `width_px`, `taper`, `shortest`, `longest`, `start_spread` (0: todos los pelos desde la raíz; 1: en cualquier lugar de la card, para cejas y barba de días), `spread`; cómo caen: `lean_deg`, `bend`, `clumps`, `clump_pull`, `wave`/`waves`, `curl`/`curls`, `frizz`, `braid_crossings`. La misma `rng_seed`, el mismo atlas.

| Atlas (`presets/strands/`) | Columnas |
|---|---|
| `straight`, `wavy`, `curly` | denso, medio, en mechones, pelos sueltos (el script de Blender pone la capa de adentro densa, la de afuera en mechones y con pelos sueltos) |
| `braid` | trenza, trenza apretada, cola, mechitas |
| `face` | ceja, pestaña, barba de días, pelusa |

`presets/kinds/`: straight, straight_sparse, wavy, wavy_sparse, curly, coily, clumped, flyaway, braid, brow, lash, stubble, fuzz. `HairStrandPainter` es el núcleo que pinta una columna, como datos puros.

## Shaders

| Shader | Aspecto | Borde |
|---|---|---|
| `hair_cards` | Kajiya-Kay: dos brillos a lo largo de los pelos (uno blanco y uno teñido, corrido hacia abajo), una difusa suave que envuelve, un brillo desde atrás; color de la raíz a la punta | Tramado o cortado |
| `hair_cards_soft` | Lo mismo | Suave, mezclado |
| `hair_physical` | Pelo real: color de `melanin` y `redness` (más `dye`, pelos `grey`, `tip_lighten`), luz de los tres lóbulos de Marschner (un brillo blanco, un resplandor de color a través del pelo, un segundo brillo de color) | Tramado o cortado |
| `hair_physical_soft` | Lo mismo | Suave, mezclado |
| `hair_toon` | Un color iluminado y uno de sombra con una línea dura, un anillo de ángel que gira con la luz, un borde de luz; para una malla de pelo sólida (sin `strands`; con UVs y tangentes el anillo baja por sus UVs, sin ellas baja por el mundo) o cards | Cortado |
| `hair_toon_outline` | El contorno del pelo toon, en píxeles a cualquier distancia: el Next Pass del material toon | — |
| `hair_fur_shell` | Pelaje: pelos que crecen en el shader a través de las copias de `HairShells3D`, Kajiya-Kay a lo largo de ellos, peinados y meciéndose | Cortado |

Los shaders de cards comparten (`hair_card_surface.gdshaderinc`): `strands` y `flow` (un atlas y su flujo), `density` (pelo más lleno), `keep_far` (la cobertura se mantiene lejos), `strand_shade`, `occlusion` (más oscuro junto al cuero cabelludo), `root_fade` (cada pelo empieza a su manera a lo largo de la card, para que la línea del pelo sea suave en vez de los extremos cuadrados de las cards; 0 para cejas y pestañas), `edge` (Dither Moving, Dither Still, Cut), `cut`, y el aleteo propio de cada card (`flutter_m`, `flutter_hz`).

| Preset de material | |
|---|---|
| `cards_black`, `cards_brown`, `cards_blonde`, `cards_ginger`, `cards_grey` | Kajiya-Kay |
| `physical_black`, `physical_brown`, `physical_blonde`, `physical_ginger`, `physical_auburn`, `physical_platinum`, `physical_salt_pepper`, `physical_dyed_teal`, `physical_coily`, `physical_braid` | Physical |
| `toon_black`, `toon_blonde`, `toon_violet` (malla sólida, con contorno), `toon_cards` | Toon |
| `toon_outline` | El contorno que comparten los looks toon sólidos (su Next Pass); para uno propio, una copia como Next Pass de tu copia |
| `cards_soft_face`, `physical_soft_face`, `toon_face` | Cejas y pestañas (el atlas face) |
| `fur_short`, `fur_long`, `fur_stubble`, `fur_velvet` | Capas de pelaje |

**Tu propio shader.** `#include "res://addons/hair_kit/shaders/hair.gdshaderinc"` en un shader spatial te da: `hair_cutoff()` (el borde, para `ALPHA_SCISSOR_THRESHOLD`), `hair_keep_cover()`, `hair_along()` (hacia dónde va un pelo según un flujo), `hair_sheen()` (Kajiya-Kay), `hair_marschner()`, `hair_melanin_color()`, `hair_wrap()`, `hair_flutter()`. O incluí `hair_cards_body.gdshaderinc` / `hair_physical_body.gdshaderinc` después de tus propias líneas `shader_type` y `render_mode`.

## Mechones (`HairLocks3D`)

Un `SpringBoneSimulator3D` que se arma solo. Un mechón empieza en un hueso cuyo nombre empieza con `prefix` cuando el de su padre no, y baja por el hijo que también (`Hair07.0`, `Hair07.1`… del script; `hair_L_01`, `hair_L_02`… de otro programa). Los encuentra al entrar al árbol (de nuevo bajo otro esqueleto), cuando cambia `prefix` y con **Find locks**; `found` dice lo que encontró. Cada mechón recibe un setting: rígido en la raíz y `loose_tip` de eso en la punta, `drag`, `gravity`, `thickness_m` contra las colisiones que tiene abajo, su rigidez, arrastre y gravedad desviados hasta `variation` (sorteado una vez de su `rng`: ajustar nunca vuelve a sortear). Los settings se vuelven a hacer cada vez que entra al árbol y no se editan a mano: el editor no guarda ninguno (los borra alrededor de un guardado) y el plugin los deja fuera del inspector. `wind` (en el mundo, m/s) sopla con ráfagas (`gust`, `gust_hz`) a través del `external_force` de Godot, que es suyo. `shake(strength)` sacude los mechones, como lo haría un movimiento brusco de la cabeza.

## Pelaje (`HairShells3D`)

Un `MeshInstance3D` bajo otro con UVs (avisa si no las tiene): dibuja la malla de su padre `shells` veces, cada copia un poco más afuera, con el esqueleto de su padre, en un draw call. El material de pelaje hace crecer los pelos a través de ellas: `length_m`, `density` (pelos a lo ancho de una unidad de UV), `thickness`, `taper`, `length_variation`, una `mask` (R dónde crece, G qué tan largo), `comb` (hacia dónde cae, en el mundo), `sway_m`/`sway_hz`, colores, brillo y `pattern` (una textura que multiplica el color: manchas, rayas). Dale al material propio del padre el color de la raíz del pelaje: es la piel entre los pelos. Si no se elige ninguno, muestra una copia de `fur_short`, suya: ajustala ahí y **Save As** un `.tres` para volver a usarla. Las copias se hacen con la malla del padre al cargar (no se guardan) y de nuevo cuando cambia su malla (también editada en su lugar), su skin o su esqueleto; los blend shapes no se copian. No dan sombra (la da el padre), y sus límites crecen con el largo, el peinado y el balanceo del pelaje.

## API

### `HairStrandKind` (Resource)

`count`, `width_px`, `taper`, `shortest`, `longest`, `start_spread`, `spread`, `lean_deg`, `bend`, `clumps`, `clump_pull`, `wave`, `waves`, `curl`, `curls`, `frizz`, `braid_crossings`; `spread_along() -> bool` (pelos en cualquier lugar de la card), `turns() -> bool` (rulos o una trenza: el brillo necesita el flujo).

### `HairStrands` (Resource)

| | |
|---|---|
| `columns: Array[HairStrandKind]` | Las columnas del atlas, de izquierda a derecha |
| `column_width`, `height` | Píxeles (128, 1024) |
| `rng_seed: int` | La misma semilla, el mismo atlas (0: una semilla propia en cada horneado) |
| `strands_texture`, `flow_texture` | Las escribe Bake: el `strands` y el `flow` de un material |
| `column_rect(index) -> Rect2` | El rect de UV de una columna |
| `paint(rng = null) -> Dictionary` | `{"strands": Image, "flow": Image}`, sin escribir |
| `bake(rng = null) -> Error` | Pinta, escribe `<nombre>.png` y `<nombre>_flow.png` al lado del recurso y los carga (el recurso tiene que estar guardado antes). **Bake** en el inspector |

### `HairCardMesh` (PrimitiveMesh)

`shape` (`Shape.FLAT`, `FOLDED`, `TUBE`, `CROSS`), `length_m`, `width_m`, `taper`, `segments`, `sides`, `fold_deg`, `bend_deg`, `twist_deg`, `curl_turns`, `curl_radius_m`, `atlas_columns`, `atlas_cell`, `card_seed`, `layer`; `cell_rect() -> Rect2`, `card_value() -> float`.

### `HairLocks3D` (SpringBoneSimulator3D)

| | |
|---|---|
| `prefix: String` | El comienzo de los nombres de los huesos de los mechones (por defecto `Hair`) |
| `stiffness`, `loose_tip`, `drag`, `gravity`, `thickness_m` | Cómo se mueven los mechones (la rigidez en la raíz, la parte que queda en la punta) y qué tan gruesos son contra las colisiones |
| `variation: float` | Cuánto se desvía cada mechón de esos números (0.4: hasta un 40 % más o menos) |
| `tip_direction`, `tip_length_m` | Hacia dónde apunta el último hueso de un mechón (From Parent sirve para cualquier rig) y cuánto pasa la punta más allá de él |
| `wind: Vector3`, `gust`, `gust_hz` | El viento en el mundo (m/s) y sus ráfagas |
| `rng_seed: int`, `rng: RandomNumberGenerator` | Su propio azar desde `rng_seed` (0: una semilla propia en cada corrida), o el del juego en `rng` (entonces `rng_seed` no lo toca) |
| `locks: HairLockSet` | El núcleo: los mechones encontrados (`chains`, `names`, `count()`) |
| `found: String` | Lo que encontró (solo lectura, en el inspector) |
| `find_locks()` | Los vuelve a encontrar (**Find locks**) |
| `shake(strength = 1.0)` | Sacude los mechones (**Shake**, también en el editor) |
| `describe() -> String` | Los mechones y sus huesos, una línea cada uno |

### `HairShells3D` (MeshInstance3D)

`shells: int` (de 2 a 64, por defecto 16); `rebuild()`; `static shell_mesh(source, count) -> ArrayMesh` (las copias, el UV2.x de cada una dice qué tan afuera está). Sin Material Override muestra una copia de `fur_short`, suya para ajustar. No da sombra.

### `HairLockSet` (RefCounted)

`find(names, parents, prefix, rng) -> int`, `find_in(skeleton, prefix, rng) -> int`, `count()`, `chains`, `names`, `number(lock, Stray, base, variation) -> float` (`Stray.STIFFNESS`, `DRAG`, `GRAVITY`). Sin rng todos los mechones son iguales.

### `HairStrandPainter` (RefCounted)

`paint(kind, rng, column_width, column_height)`, `strands_image() -> Image`, `flow_image() -> Image`, `covered_share() -> float`; `coverage`, `strand`, `depth`, `flow` (la columna, como arrays).

## Querés → escribís

| Querés | Escribís |
|---|---|
| Pelo en tu personaje | El script de Blender, después un look de `presets/materials/` en `Hair` y un `HairLocks3D` |
| Pelo de otro programa | Cards con las UVs, tangentes y colores de [Cards](#cards); huesos llamados `Hair…` (o cualquier prefijo) |
| Cualquier color de pelo real | `physical_*`: `melanin` (de 0 blanco a 0.8 negro) y `redness` (de 0 ceniza a 1 colorado) |
| Pelo teñido, canas, puntas aclaradas por el sol | `dye`, `grey`, `tip_lighten` |
| Pelo mojado o con aceite | `roughness` más bajo (physical), brillos más finos (cards) |
| Pelo de anime | `toon_*` (una malla sólida, el contorno como Next Pass) o `toon_cards` |
| Cejas y pestañas | `--style brows,lashes` y un material `*_soft_face` / `toon_face` |
| Rulos, crespo, una trenza | `presets/strands/curly.tres` o `braid.tres`, o un `HairStrandKind` con `curls` o `braid_crossings` |
| Tus propios pelos | Un `HairStrands` con tus tipos, **Bake**, sus texturas en el material |
| Pelaje, barba de días, terciopelo | `HairShells3D` bajo la malla, `fur_*` |
| Pelaje solo en algunas partes | La `mask` del pelaje (R: dónde; G: qué tan largo) |
| Pelo que vuela con el viento | `locks.wind = Vector3(...)` |
| Pelo que reacciona a un golpe o un salto | `locks.shake(strength)` |
| Pelo más rígido o más suelto | `stiffness`, `loose_tip`, `gravity` |
| Los mismos mechones en cada corrida | `rng_seed`, o el `rng` de la partida |
| Unas pocas cards en Godot | `HairCardMesh` en un `MeshInstance3D` |

## Consejos

- **El borde.** `Dither Still` (el de por defecto) queda quieto sin TAA: granulado de cerca, nunca parpadea. Con TAA o FSR 2 prendido, elegí `Dither Moving`: el tramado que se mueve se vuelve una translucidez suave. `Cut` es un borde limpio y duro (toon, de lejos, lo más barato).
- **El brillo desde atrás** (`backlight_glow`, `backlit`) es la luz que pasa a través del pelo hacia una luz que está detrás: esa luz necesita sombras prendidas, o ilumina toda la cabeza en vez de sus bordes. Una `DirectionalLight3D` de contraluz con sombras, detrás del personaje, lo resuelve. Con `hair_cards` su color es `backlight_color`: a un look propio dale el color de su pelo, más claro, y al pelo oscuro uno tenue (el pelo oscuro deja pasar poca luz); `hair_physical` lo toma de `melanin`.
- **Una línea del pelo con escalones** (pelo tirado para atrás, un corte corto): los extremos cuadrados de las raíces de las cards. `root_fade` (0.08 por defecto) hace empezar cada pelo un poco más abajo en su card; subilo para una línea del pelo más suave, bajalo si se ve el cuero cabelludo en las raíces.
- **Cejas, pestañas, un flequillo** pegados a la piel se ven mejor con un material suave (`*_soft_face`): bordes mezclados, ordenados por malla. Que sean pocos y en una malla propia; el resto del pelo, con tramado.
- **La inclinación de un pelo** (`lean_deg`) se mide en los 128 × 1024 píxeles de la columna: en una card corta para su ancho (la de una ceja) se ve dos o tres veces más empinada.
- **Los colores** en los shaders son sRGB, como en el inspector: las raíces oscuras se oscurecen todavía más en las cuentas de la luz. Si el pelaje o el pelo se ve negro, aclará `root_color` antes de subir la luz.
- **Costo.** Una card es barata; lo que cuesta es el overdraw: contá las capas en pantalla, no las cards. Menos `shells` y menos `density` de lejos; `--cards 0.6` para una multitud.
- **El pelo fino de lejos** se ralea cuando los mipmaps de la textura lo promedian: `keep_far` mantiene su cobertura; `density` lo llena.
- **Mechones y animación.** `HairLocks3D` es un modificador del esqueleto: en cada frame balancea los mechones desde la pose que dejó la animación.

## Tests

```bash
godot --headless --path hairkit_lab --import
godot --headless --path hairkit_lab --script res://addons/hair_kit/tests/hair_test_runner.gd
```

`HAIRKIT TESTS PASS (61)`. En el editor real: `godot --headless --editor --path hairkit_lab -- --hairkit-editor-check` (`HAIRKIT EDITOR CHECK PASS (65)`). Con ventana: `godot --path hairkit_lab --script res://probe/look.gd -- <carpeta>` mira los cinco looks del ejemplo mínimo, una sacudida y cada parada de la galería, y los guarda (`HAIR PROBE PASS`).
