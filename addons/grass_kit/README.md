# <img src="icons/grass_kit.svg" width="32" height="32" alt=""> GrassKit

Pasto para mundos 3D, dibujado en la GPU alrededor de la cámara:
- **Pintado a mano:** pinceles en la vista 3D pintan dónde crece el pasto, qué tan alto, el color del suelo bajo él y dónde crece cada tipo de hoja (flores). Cada trazo se deshace.
- **Celdas:** las hojas están en celdas cuadradas que se mueven con la cámara.
- **Distancia:** las celdas cercanas tienen más hojas, las lejanas menos y más anchas, y nada salta.
- **El suelo:** sale de los colliders del juego: alturas exactas, la pendiente y la normal por la que crecen las hojas.
- **El viento:** un viento compartido las mueve, y el suelo, los árboles o las partículas del juego pueden leer el mismo viento.
- **Manchas:** pintura, sangre, aceite, nieve o barro que caen durante el juego y tiñen las hojas y el suelo en el mismo lugar.
- **Copas de un solo volumen:** un árbol cuya copa son tarjetas de hojas se ilumina como una sola bola, con un lado de luz y uno de sombra, en vez de tarjeta por tarjeta.
- **Copas por masas:** o cada masa de hojas con su luz y su sombra, horneadas en la malla con un botón, y hojas que brillan a contraluz.
- **Las hojas:** la hoja propia del kit, o cualquier malla con texturas PBR, mezcladas por peso.

No tiene red, reglas de juego ni autoload, y GrassKit no depende de ningún otro kit.

```bash
./install.sh --addon /path/to/godot-project grass_kit
```

Habilitá el plugin **GrassKit**. Trae las herramientas de la vista 3D, y agrega los uniforms globales de shader de GrassKit a Project Settings (solo los que falten, también después de actualizar). Los nodos funcionan sin él.

**Ejemplos:**

- `examples/minimal_3d/minimal_3d.tscn`: lo mínimo, un piso y un campo (abajo, [Ejemplo mínimo](#ejemplo-mínimo)).
- `examples/grass_3d/grass_3d.tscn`: lomas de pasto con:
- un sendero de tierra pintado con los pinceles, pasto corto a sus lados, manchas de flores y una mancha seca;
- un caminante que pisa un sendero que se vuelve a levantar detrás de él;
- campamentos despejados por grupo, y un claro puesto a mano;
- un montículo demasiado empinado para el pasto;
- un suelo que se encuentra con el pasto, cerca y lejos.

`examples/stains_3d/stains_3d.tscn` mancha el pasto: clic mancha, arrastrar salpica para ese lado, Shift + clic deja un charco que crece, 1 a 5 cambian la sustancia y Espacio limpia.

`examples/crown_3d/crown_3d.tscn` pone el mismo árbol cuatro veces: tarjeta por tarjeta, una bola, por masas, y por masas con la luz que atraviesa las hojas. Espacio pasa el sol de adelante a atrás.

Teclas de `grass_3d`:
- **1 2 3:** calidad.
- **L:** el look siguiente (verano, otoño, flores).
- **T:** una tormenta que sube o se calma.
- **G:** pasto apagado y prendido.
- **C:** un cráter bajo el mouse.

## Empezar

1. **Agregá un GrassField3D** al mundo, en el origen. Se arma solo:
   - un suelo ajustado a los colliders de la escena;
   - el look meadow;
   - calidad media;
   - un viento.

   Si la escena ya está guardada, también hornea el suelo; si no, usá **GrassKit ▸ Bake ground** cuando la guardes. El pasto se ve alrededor de la cámara de la vista 3D.
2. **Seleccionalo.** La vista 3D muestra arriba el menú **GrassKit** y cuatro pinceles, y abajo los ajustes del pincel.
3. **Pintá.** Elegí un pincel y pintá sobre el suelo; Ctrl (Cmd en Mac) borra. El pasto sigue al pincel, así ves lo que pintás donde sea.
4. **Guardá la escena.** Los mapas pintados quedan dentro del archivo del suelo, `<escena>_grass_ground.res`.

Para cambiar el look, elegí otro `.tres` de `addons/grass_kit/looks/` (meadow, autumn, lush, silvergrass, steppe), o duplicá uno y editalo. Para cambiar el costo, apretá **Low**, **Medium** o **High** en el inspector de la calidad y leé la línea de costo debajo de los botones.

## Ejemplo mínimo

`examples/minimal_3d/minimal_3d.tscn` (F6): un piso de 100 × 100 m con collider y un campo de pasto alrededor de la cámara. Espacio cambia el look.

```
Minimal3D (minimal_3d.gd)
├── Environment, Sun, Camera
├── Floor (StaticBody3D)
│   ├── Shape            # BoxShape3D: de acá lee el suelo el pasto
│   └── Mesh             # su material usa floor.gdshader
└── %GrassField3D        # ground (área por defecto), look = meadow.tres, quality (media), wind
```

El script hornea el suelo al arrancar. En un juego no hace falta: apretás **Bake ground** en el editor, pintás y guardás, y el suelo viene horneado en su archivo.

```gdscript
# minimal_3d.gd (lo esencial)
@onready var field: GrassField3D = %GrassField3D


func _ready() -> void:
	await get_tree().physics_frame  # un collider está en el espacio de física un frame después de entrar
	field.bake_ground()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		field.look = LOOKS[(LOOKS.find(field.look) + 1) % LOOKS.size()]  # solo uniforms: nada se reconstruye
```

El piso se encuentra con el pasto lejano sin costura porque su shader incluye `grass_ground.gdshaderinc`:

```glsl
// floor.gdshader
shader_type spatial;

#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"

uniform vec3 soil_color : source_color = vec3(0.33, 0.27, 0.18);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = grasskit_ground_color(soil_color, world_position.xz, 1.0);
	ROUGHNESS = 0.95;
}
```

## Pintar a mano

| Pincel | Pinta | Ctrl (Cmd) |
|---|---|---|
| **Grass** | Dónde crece el pasto (un sendero, una mancha pelada) | Sin pasto |
| **Height** | Qué tan alto crece: la **Height** de la barra contra la del look (0.5 = la mitad de alto) | Vuelve a la altura del look |
| **Colour** | El color del suelo bajo el pasto, el del selector de color de la barra | Vuelve al color de suelo del look |
| **Kind** | Dónde crece el tipo elegido en la barra (flores entre las hojas) | Acá no |

**Shift** suaviza cualquier mapa bajo el pincel.

La barra bajo la vista 3D:
- **Size**, **Strength** (cuánto avanza un toque) y **Falloff** (cuánto del radio se desvanece).
- **Noise**: un borde irregular, fijo en el mundo, así pasar de nuevo por un lugar hace crecer una sola mancha natural.
- **Erase**: borrar sin mantener Ctrl.
- **Map**: muestra el mapa del pincel sobre el suelo. Verde tiene pasto y rojo no; azul es más bajo y naranja más alto; el color mismo; magenta donde crece el tipo.
- El tamaño del mapa y las hojas a la vista.

La presión de un lápiz de tableta escala la fuerza.

| Tecla sobre la vista 3D | Hace |
|---|---|
| Botón izquierdo | Pinta |
| Ctrl / Cmd + botón izquierdo | Borra |
| Shift + botón izquierdo | Suaviza |
| `[` `]` | Pincel más chico, más grande |
| `-` `=` | Menos fuerza, más fuerza |
| Esc | Baja el pincel (la vista vuelve a seleccionar) |

Son las teclas de Terrain3D, así que te van a resultar conocidas.

**El menú GrassKit:**
- **Bake ground**.
- **Fit area to the colliders**: el área sigue a los colliders de la escena. Lo pintado queda donde está, y las partes nuevas se hornean.
- **Set up what is missing**.
- Para el mapa del pincel:
  - **Fill** con el valor del pincel: con Erase prendido, nada de pasto en ningún lado, y después pintás dónde crece;
  - **Clear**: como si nunca se hubiera pintado;
  - **Import from a PNG…**;
  - **Export to a PNG…**, para editarlo en Krita o Photoshop y volver a importarlo.
- **Bake ground colour**: renderiza el suelo del juego desde arriba como `color_texture` (más abajo).
- **Show the painted map** y **Shortcuts**.

**Asas en la vista 3D:**
- El área del suelo tiene un asa en cada lado. Arrastrarla mueve ese lado, deja lo pintado donde está y hornea la parte nueva.
- Un `GrassClear3D` tiene asas para su `radius` y su borde `soft`.

Cada trazo, relleno, importación, horneado, cambio de área y arrastre de asa es un paso del historial del editor (Ctrl+Z, Ctrl+Shift+Z). Proyecto ▸ Herramientas ▸ **GrassKit: Bake the open scene** hornea todos los campos de la escena.

**Dónde viven los mapas.** Un mapa es un `GrassMap`: una textura que guarda su imagen pintada dentro del archivo del suelo. Una textura hecha en otro lado también sirve: poné `density_texture`, `size_texture`, `color_texture` o una entrada de `kind_maps` en el inspector. El primer trazo sobre ella pinta una copia que queda en el suelo, y el archivo queda como estaba. Un mapa nuevo tiene `paint_texel_size` metros por texel (0,25 por defecto, nunca más de 2048 por lado).

## En el juego

| Querés | Escribí |
|---|---|
| Cambiar de bioma, estación o la paleta de un dios | `field.look = autumn` (un `.tres`), o `field.look.tip_color = …`: solo uniforms |
| Levantar una tormenta | `field.wind.strength = 1.3`, `field.wind.direction = …`: entra mezclándose en `blend_time` |
| Que el jugador elija la calidad | `field.quality = GrassQuality.preset(GrassQuality.Level.LOW)` |
| Apagar el pasto desde las opciones | `field.enabled = false`: se liberan todas las celdas |
| Un cráter o un montículo cambió el suelo | `field.ground_changed(position, radius)`: vuelve a leer los colliders ahí |
| Escribir el suelo desde los datos propios del juego | `field.ground.set_heights_image(heights)` (rojo = metros), o `set_heights(rect, func(x, z): return terrain.height_at(x, z))` |
| Quemar o gastar el pasto en el juego | `field.ground.paint(GrassGround.DENSITY, Vector2(x, z), brush)` con un `GrassBrush` (`mode = GrassBrush.Mode.ERASE`) |
| Despejar el pasto alrededor de edificios o puntos de aparición | `clearings`: un `GrassClearing` {group, radius, soft}; o un nodo `GrassClear3D` (su señal `changed` le avisa al juego) |
| Que las unidades aparten el pasto | `trample_group`, `trample_radius` (o `grass_trample_radius` en la unidad), `trample_recover` (s) para que se vuelva a levantar |
| Centrar el pasto en lo que sigue una cámara de RTS | `field.center = unit` |
| Apuntar al pasto con el mouse | `field.ground.ray_hit(camera.project_ray_origin(at), camera.project_ray_normal(at))` |
| Mover árboles, partículas o el suelo con el mismo viento | `#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"` |
| Que el suelo se encuentre con el pasto, y muestre tierra en un sendero pintado | `#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"` |
| Que las hojas salgan del suelo: la raíz lleva su color y se funde en el de la hoja | **Bake ground colour**, y después `look.ground_tint = 1.0`, `look.ground_reach = 0.35` |
| Oscurecer el suelo entre las hojas, como el fondo de un césped | `look.under_shade = 0.45` (junto a `root_shade`), y hornear otra vez el color del suelo |
| Ver cuánto cuesta | `print(field.stats)`, `field.quality.describe()` |

## El suelo (`GrassGround`)

Dónde crece el pasto y qué tan alto está el suelo, sobre `area`.

- **Alturas.**
  - `bake()` (Bake ground, o `field.bake_ground()` desde código) tira un rayo hacia abajo en cada texel contra `collision_mask`. Guarda la altura exacta, la normal del suelo y si había suelo, todo en una textura float (`data`), así una hoja la lee una sola vez.
  - Un juego con sus propios datos de altura los escribe con `set_heights_image(image, rect)`: el rojo de la imagen es la altura en metros, NAN donde no hay suelo. Alturas en un PackedFloat32Array arman una imagen con `Image.create_from_data(w, h, false, Image.FORMAT_RF, heights.to_byte_array())`. Con 1 millón de texels tarda unos 0,3 s, contra 1,4 s de `set_heights(rect, sampler)`, que llama a `func(x, z) -> float` por texel.
- **Resolución.** Con `texel_size` de como mucho un cuarto de los triángulos del terreno, una raíz queda a menos de 5 cm del suelo exacto, aun en pendientes ásperas y empinadas (`test_roots_sit_on_the_ground` lo mide a 30° y 60°). Sobre un plano la lectura es exacta en cualquier pendiente; el error solo viene de los pliegues entre triángulos.
- **Tamaño.** `bake_cost()` dice cuántos rayos tira un horneado completo y cuántos megabytes guarda (16 bytes por texel), y el inspector avisa pasando los 64 MB. Un mapa de 2560 m a 0,5 m son 26 millones de rayos y 400 MB; a 2,5 m son 16 MB.
- **Pendientes.** `slope_fade` (grados): desde el primero, las hojas ralean y se acortan; pasado el segundo, ninguna. Las hojas crecen por la normal del suelo en su base (`look.align_to_normal`) y se enderezan hacia la punta. Su ancho queda sobre la pendiente, así ninguna base se hunde en una ladera.
- **Mapas pintados**, estirados sobre `area` (los pintan los pinceles; desde código `paint()`, `fill_map()`, `clear_map()`, `import_map()`, `export_map()`):
  - `density_texture` (rojo): blanco = pasto, negro = nada.
    - `sparse_cut` corta el pasto donde el mapa lo deja más ralo que ese valor, hasta nada en un cuarto de él. Sin eso, un borde que se desvanece de a poco deja hojas solas sobre la tierra, que parecen palitos.
  - `size_texture` (rojo): 0,5 = como dice el look, negro = plano, blanco = el doble de alto.
  - `color_texture`: el color del suelo, que va a la base de las hojas. Su alfa es cuánto cubre el `ground_color` del look. Tiene que ser el suelo **tal como se ve con el color de GrassKit bajo el pasto** (más abajo), así las raíces coinciden con lo que se ve entre ellas:
    - **GrassKit ▸ Bake ground colour**, o `await field.bake_ground_color()`, lo renderiza desde arriba. Ve las capas de render de `color_layers` (dejá los props, las unidades y los árboles fuera de ellas), sin luz ni niebla, y con las hojas del propio campo ocultas.
    - Un juego que renderiza su propia vista pone `field.ground_bake_view = true` alrededor de ese render. Antes de que dibuje cualquier campo, llama a `GrassGlobals.write_bake_view(look, ground)`. En los dos casos el shader de suelo del juego muestra el color bajo el pasto, y el juego nunca escribe él mismo los globales de GrassKit.
    - Un suelo por capas (un splat map) lo hace sin renderizar nada: `ground.set_layer_colors(weights, colors)`, con el color de cada capa. `GrassGround.mean_color(texture)` lo saca de su textura:

      ```gdscript
      ground.set_layer_colors(splat_map, [GrassGround.mean_color(mud), GrassGround.mean_color(leaves)])
      ```
    - Cualquier otra textura también sirve, como el mapa de albedo del juego.
  - `kind_maps`: dónde crece cada tipo con un `map_name` (rojo).
- **Mover el área.** `resize_area(rect)` mueve sus bordes dejando las alturas y los mapas donde están en el mundo. Es lo que usan Fit area y las asas.
- **Cambios en el juego.** Hornear o escribir alturas emite `area_changed(rect)` en el acto. El campo les da límites nuevos solo a las celdas de ahí. Pintar emite `map_painted(map)`. En los dos casos, las texturas suben a la GPU una vez al final del cuadro, tengan los cambios que tengan.

## El look (`GrassLook`)

Un `.tres` para duplicar y editar en el inspector; un juego tiene varios (una pradera, un desierto, nieve, flores) y los cambia en el juego. `looks/` trae cinco para empezar: meadow, autumn, lush, steppe y silvergrass.

**silvergrass** es pasto alto, fino y ondeante, con espigas. Las hojas miden 1 cm de ancho, así que pide otra calidad y otro viento que los demás looks:

| Recurso | Valores para empezar |
|---|---|
| `GrassQuality` | `density` 420, `near_radius` 4, `far_density` 0,2, `cell_size` 4, `min_blade_pixels` 1,2, y el `radius` más corto que sirva (12 m en un bosque) |
| `GrassWind` | `strength` 0,5, `speed` 2,5, `scale` 14 |
| `GrassGround` | `sparse_cut` 0,4 si el pasto termina de a poco contra un camino |

Con 700 hojas de 0,8 cm por m² se ve igual que con 420 de 1,1 cm, y cuesta casi el doble.

- **Forma:** `height_range` (de 0,25 a 0,8 m por defecto, justo para un RTS), `width`, `tip_width`, `lean`, `align_to_normal`, `clump_size`. Las hojas de una mata son más altas cerca de su centro, se inclinan hacia afuera y comparten su tono. Cuatro más bajo **Advanced**, todos en 0 (apagados) por defecto, evitan que las hojas se vean solas y rígidas; todos juntos hacen que el pasto se vea desprolijo, así que subilos de a uno:
  - `clump_pull`: las hojas se juntan hacia el centro de su mata y crecen parecidas en altura, así se leen como matas;
  - `lean_variation`: cuánto cambia la inclinación en reposo de una hoja a otra;
  - `droop`: la punta de una hoja larga cae por su propio peso;
  - `twist`: el lado plano de una hoja gira, al azar, lejos de hacia donde se inclina, así las hojas reciben la luz en ángulos distintos.
- **Color:**
  - `base_color` y `tip_color`, con `color_variation`;
  - `ground_tint` (cuánto del color del suelo lleva la raíz, sobre el color y la textura de la hoja: 1 = la raíz es del color del suelo), `ground_reach` (hasta dónde sube por la hoja antes de dejarle paso al color de la hoja: 1 = toda la hoja, 0,3 = un degradé corto en la raíz) y `ground_color` (donde el suelo no tiene mapa de color);
  - `fade_to_ground` y `far_grass` (donde el pasto lejano y el suelo del juego se encuentran, más abajo);
  - `roughness`.
- **Luz:** `translucency` (luz a través de las hojas desde atrás, más en la punta fina), `root_shade` (qué tan oscuro es el fondo del pasto donde crece tupido: las hojas se sombrean entre sí como lo haría la oclusión ambiental, según qué tan alto está cada punto contra la altura del pasto ahí, así una hoja corta bajo pasto alto queda oscura), `roundness` (la normal de una hoja gira hacia afuera en sus bordes), `view_thicken` (las hojas vistas de canto se ensanchan, así un campo nunca se ve ralo de costado).
- **Viento:** `wind_response`, `wind_variation` (bajo **Advanced**, 0 por defecto: cuánto cambia de una hoja a otra, así una ráfaga no peina el pasto para un solo lado), `flutter` (el temblor propio de cada hoja a través del viento), `gust_lighten` (las ráfagas aclaran las puntas y su brillo, así las olas se leen de lejos).
- **El suelo bajo el pasto:**
  - `under_grass` (0,6): cuánto toma el suelo del juego el color del pasto bajo las hojas dibujadas, así lo que se ve entre ellas se lee como más pasto y no como suelo pelado y manchado;
  - `under_relief` (0,35): cuánto de sus propias luces y sombras conserva ahí;
  - `under_shade` (0): qué tan oscuro deja la sombra de las hojas al suelo de abajo, como el fondo de un césped. La tierra al sol entre las hojas deja de leerse como claros pelados, y `root_shade` solo suma la sombra que pasa de esta, así una raíz sobre ese suelo no se sombrea dos veces. Las dos se aclaran donde el pasto crece ralo.
- **Mallas:** los tipos de hoja (más abajo).

Cada valor es un uniform del shader: otro look, o un valor cambiado, no reconstruye nada. Solo otras mallas, u otros pesos, vuelven a armar las mallas del campo.

## Tipos de hoja (`GrassMesh`)

`look.meshes` mezcla tipos de hoja por `weight`: por ejemplo 90 % la hoja del kit, 8 % una mata, 2 % una flor. Vacío es solo la hoja del kit.

- **La malla.** `mesh` es cualquier malla, como un `.glb` de Blender: y hacia arriba, la raíz en y 0. Se escala a la altura de hoja del look (por `size`) y se gira al azar. Su base crece por la normal del suelo y su punta queda derecha. El viento y el pisoteo la doblan más cuanto más alto está un vértice, o según el rojo de su color de vértice con `bend_from_color`. Vacío = la hoja del kit, una curva de Bézier cúbica. Una malla importada conserva sus niveles de detalle, y el `lod_bias` de la calidad dice qué tan pronto los toman las celdas.
- **Material.**
  - `albedo_texture`, `normal_texture`, `orm_texture` (oclusión, rugosidad, metálico);
  - `tint`;
  - `alpha_scissor` para pétalos o tarjetas recortadas. Usa el shader recortado, y la sombra de la hoja también se recorta. Dejalo en 0 para hojas comunes: opaco cuesta menos. Formas finas: mirá [recortes finos de lejos](#recortes-finos-de-lejos).
- **La paleta.** `palette` es cuánto tiñen los colores del look a este tipo: 1 para hojas, 0 para una flor con sus propios colores.
- **Dónde.**
  - `map_name` es el nombre del mapa pintado del suelo para este tipo. El pincel **Kind** lo pinta, y le pone nombre al tipo en su primer trazo. Los looks que comparten un nombre hacen crecer sus tipos en los mismos lugares, como las flores en verano y en otoño. Un nombre sin mapa pintado todavía crece en todos lados.
  - `mask_texture` es una textura propia (rojo sobre el área del suelo), que se usa cuando el suelo no tiene un mapa con ese nombre.
- **Cómo se reparten las hojas.**
  - Los tipos que crecen en todos lados se reparten una secuencia compartida con una tirada fija sobre sus pesos, así cada uno es un prefijo de su parte y la densidad sigue cambiando suave con la distancia.
  - Un tipo que crece por un mapa tiene puntos propios y suma su parte donde crece: pintar flores deja el resto de la pradera igual de densa.
  - Una celda dibuja un tipo así solo donde su mapa está pintado.
- **Para copiar:** `examples/grass_3d/flower.tres` es una flor hecha así: `flower_mesh.tres`, `flower_petals.png`, alpha scissor 0,5, palette 0, `map_name` "flower". El look de flores del ejemplo la hace crecer en las manchas pintadas.

## El viento (`GrassWind`)

El viento del mundo, compartido: el campo lo hace avanzar y cualquier shader lo puede leer.

- **Ajustes:** `direction`, `strength` (0 calma, 1 tormenta), `speed` (qué tan rápido viajan las bandas), `scale` (el tamaño de una banda) y `noise` (una textura sin costuras; vacía = la del kit).
- **Sin saltos.** La posición del patrón se lleva cuadro a cuadro, así una dirección o velocidad nueva nunca hace saltar el campo. Una dirección o fuerza nueva se alcanza en `blend_time`.
- **Congelado.** `time_override` (0 o más) lo congela, para tests y capturas.
- **Pausa.** Se mueve con el procesamiento del campo, así se detiene mientras el árbol está en pausa (modo de proceso por defecto). Poné el campo en procesar siempre para que siga soplando.
- **Compartido.** Varios campos pueden compartir un viento; avanza una vez por cuadro.
- **En las hojas.** Una brisa pareja más ráfagas donde crestan las bandas del ruido. Cada hoja también tiembla a través del viento con su propia fase, y las ráfagas aclaran las puntas que pasan.
- **Para otros shaders.** `field/grass_wind.gdshaderinc` da `grasskit_wind_wave(xz)` (0..1), `grasskit_wind_gust(xz)` y `grasskit_wind_push(xz)`.
- **Nítido con TAA y MetalFX.** Esos suavizados usan los cuadros anteriores y necesitan saber cuánto se movió cada cosa; si no, las hojas dejan una estela. El kit se lo dice solo (Forward+; `GrassClock`). En un shader propio hace falta una línea, `float now = TIME;`, escrita en el propio `vertex()`: si `TIME` aparece sólo dentro de una función, Godot no se entera de que la malla se mueve. Agrega trabajo a la placa: medido en un monte denso a 1600×900 (Apple M4), 3,5 ms para 225.000 hojas de pasto. Lo que apenas se mece, como un tronco, no lo necesita: si su shader no nombra `TIME` en ninguna parte, tampoco en `fragment()`, Godot lo dibuja una sola vez y no se ve estela.
- **Nítido o barato, a elección del jugador.** `sharp_in_wind` apaga ese trabajo doble: en la calidad del pasto (`GrassQuality`) y en cada tipo de prop (`GrassSway`, para sus `materials`). Las ráfagas siguen siendo las mismas para todos. Se puede cambiar en el juego, desde un menú de opciones: `field.quality.sharp_in_wind = false`, `tree_type.sway.sharp_in_wind = false`. El primer cambio compila los shaders y puede trabar un instante. Solo cambia algo en Forward+, donde existen esos suavizados, y el editor siempre dibuja nítido. Apagado, el `TIME` de un shader propio pasa a ser el reloj del viento: vale 0 con el viento congelado (`time_override`).
- **Una ola.** `GrassWind.show_wave(center, radius, speed, height, width, leans)`, en cada cuadro mientras corre, levanta el pasto y todo lo que se mece con el kit donde está la cresta y lo dobla a su paso. Con `height` en 0 se termina, y si nadie la llama se va sola en un cuarto de segundo. El suelo lo levanta el juego. Un shader propio la lee con `grasskit_wave_offset(xz, above)`. Un árbol al borde de la pantalla puede desaparecer un instante al subir: dale a su `MeshInstance3D` o `MultiMeshInstance3D` un `extra_cull_margin` del alto de la ola (el pasto lo hace solo).
- **Sin campo.** Un mundo cuyos árboles o partículas se mueven sin un GrassField3D: un nodo `GrassWindTicker` con el viento lo hace avanzar en cada frame (también en el editor).

## Árboles, plantas y partículas en el viento (`wind/`)

El mismo viento mueve el resto del mundo: árboles, arbustos, maíz, flores y alambrados se doblan y se mecen con las ráfagas del pasto, y el polen, las hojas y las estelas van a la deriva con él. Todo está en `addons/grass_kit/wind/` y corre en Compatibility y WebGL 2 (sin uniforms por instancia).

**Cómo se mueve un tipo de prop: `GrassSway`** (un Resource, uno por tipo, en el tipo propio del juego: `@export var sway: GrassSway`). Sus números viven solo ahí.

| | |
|---|---|
| `bend_m` | Cuánto se dobla la punta en una ráfaga plena con el viento a fuerza 1 (menos en una brisa; 0: quieto, como una piedra) |
| `height_m` | La altura donde se mueve del todo; lo de abajo se mueve menos (al cuadrado). La inclinación tiene tope en `max_lean` (un uniform del material, 0,45) de esta altura |
| `wobble_m`, `wobble_hz` | Un vaivén propio a fuerza 1 (hasta la mitad más en una ráfaga), cada modelo a su fase |
| `branch_sway`, `branch_hz`, `branch_reach_m` | Sólo para `materials`: cuánto se mecen las ramas alrededor del tronco, su ritmo y a qué distancia del tronco se mueven del todo. Se escribe en todos, así la madera va con sus hojas. Con `branch_sway` en −1 cada material conserva el suyo |
| `sharp_in_wind` | Sólo para `materials`: nítidos en el viento con TAA, FSR 2 o MetalFX (por defecto), o más baratos y con una estela suave. Ver «Nítido o barato» en El viento |
| `materials` | Materiales de modelos de este tipo dibujados solos: les escribe sus números, también en el editor |
| `custom_data() -> Color` | Lo que leen los shaders: x vaivén, y frecuencia, z curva, w altura |
| `static prepare(multimesh)`, `write_to(multimesh, i)` | Muchos modelos: el balanceo por instancia, así el tronco y las hojas de un árbol (dos materiales) se doblan juntos |
| `apply_to(material)` | Un material desde código (lo que `materials` hace con su lista) |

```gdscript
GrassSway.prepare(multimesh)          # antes de instance_count
multimesh.instance_count = spots.size()
for i in spots.size():
	multimesh.set_instance_transform(i, spots[i])
	tree_type.sway.write_to(multimesh, i)
```

`prepare` también prende los colores por instancia, en blanco: en Compatibility, Godot (4.7 y 4.8) le pasa los datos propios de un MultiMesh a `COLOR` cuando no tiene colores por instancia. Un dibujante por lotes que pide los datos de cada instancia con un enganche puede recibir `func(prop, part): return <el tipo del prop>.sway.custom_data()`.

**Los shaders.** El pie del modelo tiene que estar en su origen: la curva crece desde ahí. Sirve cualquier escala, incluso distinta en cada eje.

- `sway_leaves.gdshader`: hojas, pétalos, maíz, matas (tarjetas recortadas por el alfa de la textura, dibujadas de los dos lados). `recolor` opcional con dos colores; con `gust_lighten`, las ráfagas que pasan se ven como bandas claras. Las hojas también tienen, como uniforms del material, `branch_sway` (las partes de afuera de la copa se mecen alrededor del tronco) y `flutter` (un temblor rápido a lo largo de la planta). Los dos son una parte de la curva de cada tipo, así un material que comparten un tipo alto y uno bajo queda liviano en el bajo.
- `sway_leaves_backlit.gdshader`: las mismas hojas y los mismos uniforms, con la luz que las atraviesa (abajo, [La luz de las hojas](#la-luz-de-las-hojas-grass_leaf_lightgdshaderinc)).
- `sway_solid.gdshader`: corteza, tallos, alambrados, piedras, con musgo opcional en las caras que miran arriba. Ramas y temblor quedan en 0, así la corteza se mueve igual que sus hojas.
- `grass_sway.gdshaderinc` para los shaders propios del juego: `VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);` y `grasskit_sway_shade(MODEL_MATRIX)` (un tono por modelo). Con `bend_from_color`, una mata se dobla según el rojo de su color de vértice (0 raíz, 1 punta) en vez de su altura. Doblado, la punta baja un poco, así hace un arco.
- `grasskit_leaf_sway(VERTEX, anchor, turn, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust)`, del mismo archivo: para hojas en tarjetas cuya malla sabe de dónde nace cada una (`anchor`, por ejemplo en `CUSTOM0`). Ese punto va con la planta y la tarjeta gira alrededor de él, así la hoja se sacude sin despegarse de la rama. `turn` es un número al azar por hoja (0 a 1); `leaf_shake` (grados) y `leaf_shake_hz`, uniforms del material.
- La fase y el tono salen de dónde está parado el modelo, a un cuarto de metro: para props quietos (uno que se mueve cambia de fase mientras avanza).

**Partículas de viento.** Poné `wind/wind_particles.tscn` debajo de la cámara: polen, hojitas y estelas que nacen en una caja alrededor de ella, en el espacio del mundo (la cámara las atraviesa), van a la deriva con el empuje del viento y se ven más en una ráfaga. La caja gira con el rumbo de la cámara, nunca con su inclinación, así una cámara que mira hacia abajo no la pierde; las estelas miran a la cámara. Su raíz, un `GrassWindParticles`, fija para los tres emisores `box_center_m`, `box_half_m` (x derecha, y arriba, z atrás: -z es adelante) y `amount_ratio`, que un ajuste de calidad puede escalar; cada copia tiene los suyos. El material `wind_drift.gdshader` de cada emisor guarda su aspecto: velocidades, tamaño, color (tal cual se elige) y fundido; las tarjetas usan `soft_dot.png`.

Ejemplo: `examples/wind_3d/wind_3d.tscn`: un bosquecito en MultiMesh con un GrassSway por tipo, un árbol suelto cuyos materiales están en el GrassSway de los árboles, copas de tarjetas de hojas iluminadas como un volumen y las partículas debajo de la cámara. Espacio: brisa o tormenta. C: las copas como un volumen o tarjeta por tarjeta.

### La copa como un volumen (`GrassCrown`)

La copa de muchos árboles son tarjetas de hojas: cuadrados con una textura de hojas recortada por su alfa, cada uno girado a su manera. Cada tarjeta se ilumina según su propia normal, así que la copa se ve moteada, como hojas sueltas. Con una copa, `sway_leaves.gdshader` ilumina toda la copa como una sola bola:
- **La normal:** la de cada tarjeta gira hacia la de una bola que llena la copa. Así la copa tiene un lado de luz y otro de sombra, como un árbol pintado.
- **La profundidad:** las hojas de adentro son más oscuras y frías que las del borde.

Sirve para cualquier árbol o arbusto de tarjetas: un modelo propio, uno de un pack o uno armado en código. Las hojas se dibujan con `sway_leaves.gdshader` o con el shader propio del juego (abajo).

**En el editor:**
1. Un material de hojas por modelo de árbol: la copa es del modelo.
2. Seleccioná el árbol y apretá **Fit crown** arriba del inspector. Puede ser:
   - su malla (un MeshInstance3D, o el MultiMeshInstance3D que lo dibuja);
   - la instancia del árbol (un `.glb` o una escena);
   - un nodo que agrupa árboles;
   - varios de estos, seleccionados juntos.

   El botón mide la caja de las hojas de cada material de copa, en ese nodo y debajo de él (solo esas superficies, no el tronco), y la escribe en el material. Abajo del botón dice qué copa tiene cada material.
3. Mientras el árbol (o un nodo de arriba) está seleccionado, la vista 3D dibuja la bola de la copa con tres anillos; en un MultiMeshInstance3D, en cada árbol (los primeros 64).

Cada aprieto es un paso del historial (Ctrl+Z), y la copa se guarda con el material. Todas las instancias que dibuja ese material la toman, en cualquier lugar y con cualquier escala, también las de un MultiMesh. Una copa plana (todas las hojas en un plano) recibe la profundidad de su lado más fino, así sigue teniendo una bola (`as_crown`).

- **Un árbol partido en varios objetos** (las hojas en dos mallas, en el mismo lugar del modelo): las hojas de un mismo material hacen una sola copa.
- **Dos modelos con el mismo material de hojas** (algo común en un pack), **o las hojas de un modelo en objetos con orígenes distintos**: cada uno necesita otra copa, así que **Fit crown** no toca ese material y dice por qué. Dale a cada modelo su propio material de hojas, o juntá las hojas en un solo objeto.
- **Un `.glb`:** las hojas traen el material del modelo, guardado adentro del archivo importado, donde lo que se le escribe no se guarda. Dales tu material de copa como un archivo propio en las opciones de importación: el material, **Use External**, con un `.tres` que use `sway_leaves.gdshader`. También sirve el override de superficie de la malla en una escena heredada. Si un material de copa vive adentro del `.glb` (lo puso un script de importación), **Fit crown** no lo toca y lo dice.
- **Un material que vive adentro de otra escena** (el árbol es una escena instanciada y su material está guardado en ella): **Fit crown** no lo toca, porque guardar esta escena no lo guardaría. Abrí esa escena y ajustalo ahí.
- **Un material guardado adentro de la malla** (un `.tres` de malla con su material adentro): **Fit crown** lo ajusta, y guardar la escena lo guarda en el archivo de la malla.

Para una copa grande, de muchas tarjetas, mirá también [La copa por masas](#la-copa-por-masas-bake-crown).

| Uniform del material | |
|---|---|
| `crown_center`, `crown_size` | La caja de la copa en el espacio del modelo (m); la bola la llena, así una copa alta o ancha tiene una bola de su forma. **Fit crown** las escribe. Sin tamaño (0, el valor por defecto) no hay copa: el material se ve como antes |
| `crown_soften` | 0: cada tarjeta con su propia normal; 1: toda la copa como una bola, el aspecto pintado (1; un poco menos deja ver la luz propia de cada tarjeta) |
| `crown_inner` | Multiplica el color de las hojas de adentro: más oscuro y frío |
| `crown_outer` | Multiplica el color de las hojas del borde: más claro y cálido |

**Desde código** (una arboleda armada en código, como el ejemplo; un script de importación):

| `GrassCrown` | |
|---|---|
| `fit_node(node) -> int` | Lo que hace **Fit crown**: cada material de copa del nodo y de los de abajo, ajustado a las hojas que dibuja. Deja afuera los que comparten dos modelos |
| `fit(material, mesh, surface = -1) -> AABB` | Escribe en el material la caja de la malla (una superficie o toda) |
| `measure(mesh, surface = -1) -> AABB`, `measure_node(node)` | La caja sin escribirla |
| `shared_materials(node)` | Los materiales de copa cuyas hojas necesitan copas distintas (dos modelos, u hojas en objetos con orígenes distintos) |
| `write(material, box)`, `box_of(material) -> AABB` | Escribir y leer la copa; una caja vacía la saca |
| `as_crown(box) -> AABB` | La caja como copa: a una caja plana le da la profundidad de su lado más fino (lo que escriben `write` y `fit`) |
| `is_crown(material)`, `materials_of(node)`, `crown_nodes(node, at_most = 0)` | Si un material dibuja una copa, los materiales de copa de un nodo con sus superficies, y los nodos con hojas de copa en un nodo y debajo de él (los primeros `at_most`; 0, todos) |

**En el shader propio del juego**, por ejemplo para sumar la sombra de las nubes o otra luz:

```glsl
#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"
varying vec3 crown_ball;
varying vec3 crown_spot;

void vertex() {
	crown_ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);  // antes de que el viento mueva VERTEX
	crown_spot = grasskit_crown_spot(VERTEX);
	float now = TIME;  // así Godot sabe que se mueve
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
}

void fragment() {
	...
	ALBEDO = grasskit_from_linear(color * grasskit_crown_tint(crown_spot));
	NORMAL = grasskit_crown_normal(NORMAL, crown_ball, VIEW_MATRIX);
}
```

- **Antes del viento.** La bola y la profundidad salen de donde reposa cada hoja: una bola que se moviera con el vaivén haría parpadear la luz.
- **Dos varyings.** `vertex()` pasa cantidades que cambian en línea recta sobre la tarjeta (dónde está la hoja en la bola y la normal de la bola sin normalizar), así se mezclan exactas en una tarjeta de cualquier tamaño; `fragment()` las mide y las normaliza. La normal pasa al mundo con la inversa transpuesta del modelo: sirve con cualquier escala, también la de una instancia de un MultiMesh.
- **En `fragment()`.** La normal se mezcla ahí porque Godot ya dio vuelta la normal de la cara de atrás de cada tarjeta. La copa toma el lado de cada tarjeta que mira hacia afuera, así el frente y el dorso de un mismo lado reciben la misma luz; donde la tarjeta queda de canto a la bola ese lado se apaga de a poco, sin costura. Mezclada en `vertex()`, la mitad de las tarjetas (las que muestran el dorso) volverían a verse al revés.
- **La luz envolvente sigue.** `sway_leaves` conserva `diffuse_lambert_wrap`; su `roughness` (0,9) dice cuánto envuelve la luz, así que bajarlo marca más el borde entre luz y sombra.
- **Web.** Solo uniforms del material: corre en Compatibility y WebGL 2, y los datos propios del MultiMesh quedan libres para el juego.

### La copa por masas (**Bake crown**)

Un árbol real no es una bola: es un montón de masas de hojas, cada una con su lado de luz y su sombra. **Bake crown** busca esas masas y las deja en la malla: la normal de cada hoja sale de su masa, y el rojo del color de vértice dice cuánta luz llega hasta ahí.

**Cuál conviene:**

| | |
|---|---|
| Tarjeta por tarjeta (sin copa) | Matas y arbustos chicos, de pocas tarjetas |
| Una bola (**Fit crown**) | Copas redondas, árboles chicos o lejanos, un aspecto pintado. No toca la malla. Un material por modelo |
| Por masas (**Bake crown**) | Árboles grandes que se ven de cerca, copas irregulares, cientos de tarjetas. Muchos modelos con un solo material. También con un StandardMaterial3D |

**En el editor:**
1. Guardá la escena. Seleccioná el árbol (lo mismo que con **Fit crown**).
2. Al lado del botón, poné el tamaño de una masa en metros: el ancho de las hojas alrededor de la punta de una rama. Arranca en un cuarto de la copa.
3. Apretá **Bake crown**. La malla nueva queda en un archivo al lado de la escena (`<escena>_<nodo>_crown.res`), el árbol pasa a usarla y su material prende `crown_baked`. La malla importada no se toca.
4. Para que se note más, poné `sway_leaves_backlit.gdshader` en el material. Con `sway_leaves.gdshader` la luz es más envolvente y las masas se ven suaves; bajar `roughness` las marca. En Mobile, además, `sway_leaves.gdshader` deja la sombra un poco más celeste que en los otros renderers; la versión backlit no.

Ctrl+Z vuelve a la malla de antes (el archivo queda). Apretarlo otra vez con otro tamaño escribe el mismo archivo. **Fit crown** después de hornear vuelve a una sola bola.

- **Un `.glb` instanciado:** lo de adentro no se guarda en tu escena, así que el botón no lo toca y lo dice. Lo mejor es hornearlo al importar: en Import, **Import Script › Path**, poné `addons/grass_kit/editor/grass_crown_import.gd` y reimportá. Lo toman todas las copias. Para otro tamaño de masa, un script tuyo que lo extienda y cambie `clump_m`. Para una sola copia, prendé **Editable Children**.
- **Con un StandardMaterial3D** (recortado por alfa y con **Cull Mode** en Disabled): anda, sin viento y con un límite. Godot da vuelta la normal del dorso de cada tarjeta, así que algunas hojas del borde se iluminan al revés. Para oscurecer el interior, prendé **Vertex Color › Use as Albedo**.
- **El color de vértice:** si la malla no tenía, o era gris, la luz va en los tres canales. Si guardaba otra cosa en verde, azul o alfa, eso queda y solo cambia el rojo. Un material con `bend_from_color` necesita ese rojo para doblarse: sus hojas no se hornean.
- **Pocas tarjetas grandes** (unas cien): no alcanzan para dibujar masas, y se ve casi como una bola.
- **Una copa partida en varias mallas:** cada malla se hornea sola, y las masas de una no le dan sombra a la otra. Juntá las hojas en un objeto.
- **Un modelo que ya trae las normales de la copa** (hechas en Blender, por ejemplo): prendé `crown_baked` a mano, sin hornear.

**Desde código:** `GrassCrown.bake_node(tree, 1.2)` hornea el árbol en masas de 1,2 m.

| `GrassCrown` | |
|---|---|
| `bake_node(node, clump_m = 0.0) -> int` | Hornea las mallas de hojas del nodo y de los de abajo, las pone en su lugar y prende `crown_baked`. Una malla que usan varios nodos se hornea una vez |
| `bake(mesh, clump_m = 0.0, surfaces = []) -> ArrayMesh` | Una copia horneada de la malla (esas superficies, o todas). Conserva materiales, nombres, niveles de detalle y canales propios. La misma malla da siempre lo mismo |
| `leaf_nodes(node, at_most = 0)`, `leaf_surfaces(node)` | Los nodos con hojas que se pueden hornear, y cuáles de sus superficies lo son |
| `clump_of(mesh) -> float`, `reads_baked(material) -> bool` | El tamaño de masa de una malla horneada (0: no lo está), y si un material la lee |
| `mesh_of(node)`, `set_mesh_of(node, mesh)` | La malla que dibuja un MeshInstance3D o un MultiMeshInstance3D |

Una copa de 8.000 triángulos tarda alrededor de una décima de segundo en un Mac M4: horneala en el editor o en una carga, no en medio del juego. Dibujarla no suma texturas ni draws.

**En el shader propio del juego**, sobre las líneas de la copa de arriba:

```glsl
varying float crown_light;  // en vertex(): crown_light = COLOR.r;

void fragment() {
	...
	color *= grasskit_crown_shade(crown_light);
	NORMAL = grasskit_crown_sides(NORMAL, FRONT_FACING, VERTEX);
}
```

Con `crown_baked` apagado (el valor por defecto) las dos líneas no cambian nada. Si de día la copa horneada se ve con un velo celeste, es el reflejo del cielo en las hojas que miran para otro lado: `SPECULAR = 0.0;` lo saca.

### La luz de las hojas (`grass_leaf_light.gdshaderinc`)

Una hoja con el sol atrás brilla, y una que mira al cielo recibe más cielo. `sway_leaves_backlit.gdshader` ya lo tiene. En un shader propio son tres líneas:

```glsl
#include "res://addons/grass_kit/wind/grass_leaf_light.gdshaderinc"
varying vec3 leaf_face;

void fragment() {
	...
	leaf_face = grasskit_leaf_face(VERTEX, VIEW);  // después de escribir NORMAL
	AO = grasskit_leaf_sky(NORMAL, leaf_face, VIEW_MATRIX);
}

void light() {
	DIFFUSE_LIGHT += grasskit_leaf_light(NORMAL, leaf_face, LIGHT, VIEW) * ATTENUATION * LIGHT_COLOR / PI;
}
```

| Uniform del material | |
|---|---|
| `leaf_through` | Cuánta luz atraviesa la hoja, más al mirar hacia la luz (0,9) |
| `leaf_sky` | Cuánto depende la luz del cielo de hacia dónde mira la hoja (1; 0: igual en todas) |

Corre en Forward+, Mobile y Compatibility. En `sway_leaves_backlit.gdshader`, `roughness` no hace nada.

### Recortes finos de lejos

Las agujas de pino, los helechos o las ramitas recortadas por el alfa de una textura desaparecen con la distancia: cada mipmap más chico las promedia hasta que nada pasa el corte. En la importación de la textura (Godot 4.8 o posterior), prendé **Mipmaps › Preserve Alpha Test Coverage**, con **Alpha Test Threshold** en tu corte (`alpha_cut` o `alpha_scissor`, 0,5 por defecto). Medido con agujas de pino que cubren el 20 % de la textura: a 16 píxeles quedaba el 4 % sin la opción y el 21 % con ella. Las hojas anchas y los pétalos, como los del kit, conservan su cobertura solos.

## El suelo del juego (`grass_ground.gdshaderinc`)

Incluilo en el shader del suelo del juego así el suelo y el pasto se encuentran sin costura:

```glsl
#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"
...
float grass = grasskit_painted_grass(xz);          // el mapa de densidad pintado: 0 en un sendero
vec3 ground = grasskit_from_linear(mix(grasskit_to_linear(soil), grasskit_to_linear(ground_color), smoothstep(0.1, 0.7, grass)));
vec3 colour = grasskit_to_linear(grasskit_ground_color(ground, xz, grass));
ALBEDO = grasskit_from_linear(colour * (1.0 + grasskit_ground_bands(xz, 0.12)));
```

- `grasskit_ground_color(rgb, xz, grass_here)`:
  - bajo las hojas dibujadas, el suelo toma el color del pasto según el `under_grass` del look, conserva `under_relief` de sus luces y sombras y queda en su sombra (`under_shade`);
  - desde donde las hojas se desvanecen, va al color al que se desvanece el pasto lejano, así el borde del pasto dibujado nunca se ve.
- `grasskit_painted_grass(xz)`: dónde el mapa de densidad del suelo hace crecer pasto (1 donde no hay nada pintado, 0 fuera del área). Un sendero pintado con el pincel Grass puede mostrar la tierra propia del juego.
- `grasskit_ground_bands(xz, amount)`: bandas claras donde las ráfagas cruzan el suelo.
- `grasskit_under_cover(xz, grass_here)`: cuánto tapan el suelo ahí las hojas dibujadas (1 debajo de ellas, 0 donde ya se desvanecieron al color lejano). Con eso se apaga lo que las hojas esconderían: el brillo de la tierra contra un sol bajo y el relieve de su normal map (`SPECULAR = 0.3 * (1.0 - cover * 0.9)`, `ROUGHNESS = mix(roughness, 1.0, cover)`, `NORMAL_MAP_DEPTH *= 1.0 - cover * 0.6`).
- `grasskit_ground_stain(xz, ALBEDO, ROUGHNESS, SPECULAR)`: las manchas de un `GrassStainMap3D`, al final de `fragment()` ([Manchas](#manchas-grassstainmap3d)).

Las lomas del ejemplo usan las tres primeras.

**Un suelo que no puede incluirlo** (un terreno de otro addon, por ejemplo) puede tomar la sombra de contacto como imagen: `ground.shade_image()` da, sobre `area`, cuánta luz tapa el pasto (rojo, de 0 a 1). Con eso el suelo oscurece su `AO` o su `ALBEDO`, y el pasto deja de verse flotando. No cuesta sombras reales, que además casi no se notan entre hojas tan finas.

Los valores son uniforms globales de shader:
- `grasskit_wind`, `grasskit_wind_offset`, `grasskit_wind_time`, `grasskit_wind_noise`, `grasskit_wind_flow`;
- `grasskit_field`, `grasskit_grass`, `grasskit_under`;
- `grasskit_density`, `grasskit_area`;
- `grasskit_stain_map`, `grasskit_stain_area` (los escribe el `GrassStainMap3D`).

El plugin agrega los que falten a Project Settings cada vez que arranca el editor y no toca ningún otro. Deshabilitarlo los deja, por si un shader del juego los lee. Sin el plugin, un campo los declara antes de que compilen sus propios shaders. Un solo campo por mundo los escribe.

**En todos los renderers, un solo color.** Los colores compartidos de GrassKit son lineales. Forward+ y Mobile sombrean en lineal, mientras que Compatibility toma los colores `source_color` y ALBEDO tal como vienen. `grasskit_ground_color()`, las hojas, los shaders de balanceo y las partículas de viento convierten según `CURRENT_RENDERER` (`field/grass_color.gdshaderinc`), así el suelo bajo el pasto, el pasto lejano y los props se ven igual en los tres. Un shader propio del juego que mezcla, tiñe o sombrea colores hace lo mismo: cada color por `grasskit_to_linear()`, la cuenta, y el resultado por `grasskit_from_linear()` (las dos no hacen nada fuera de Compatibility); un color × textura simple no necesita ninguna.

## La calidad (`GrassQuality`)

| Ajuste | Qué hace |
|---|---|
| `density` | Hojas por m² cerca del centro |
| `radius`, `near_radius`, `far_density` | Densidad completa hasta `near_radius`, raleando hasta `far_density` en `radius`, nada más allá |
| `cell_size`, `tiers` | Celdas del anillo, y cuántos juegos de menos hojas por distancia |
| `segments` | Los segmentos de las hojas más cercanas (1, 2, 4 u 8), a la mitad en cada paso hacia afuera hasta un triángulo |
| `min_blade_pixels` | Las hojas lejanas se ensanchan en vez de achicarse por debajo de estos píxeles (sin parpadeo) |
| `near_fade` | Las hojas así de cerca del lente se achican hasta el suelo, así ninguna llena la pantalla |
| `cast_shadows` | Las hojas proyectan sombra |
| `sharp_in_wind` | Nítidas en el viento con TAA, FSR 2 o MetalFX (por defecto), o más baratas y con una estela suave. Ver «Nítido o barato» en El viento |
| `gi_mode` | Cómo toma las hojas la iluminación global (SDFGI, VoxelGI, LightmapGI), como el de un `GeometryInstance3D`. Disabled (por defecto) deja las celdas afuera, y con SDFGI o un VoxelGI igual reciben su luz; Static deja que SDFGI o el horneado de un VoxelGI tome celdas que aparecen y desaparecen con la cámara; con un LightmapGI, Dynamic las ilumina con sus sondas |
| `lod_bias` | Qué tan pronto pasa la malla propia de un tipo a sus niveles de detalle más gruesos, como el de un `GeometryInstance3D`: 1 (por defecto) es el de Godot, más bajo pasa antes, más alto después. Godot elige el nivel por el tamaño propio de la malla, no por la altura de hoja a la que la dibuja el kit, así que una malla hecha más alta que sus hojas mantiene el detalle demasiado lejos; la altura de hoja dividida por la altura de la malla da lo que Godot elige para una malla hecha del tamaño de la hoja. Cada celda toma un nivel para todas sus hojas de un tipo y cambia entera, sin mezcla. Solo una malla con niveles de detalle tiene alguno (**Generate LODs** al importar, prendido por defecto); la hoja del kit no tiene |

En el inspector, los botones **Low**, **Medium** y **High** ponen un preset (un paso que se deshace), y la línea **cost** debajo dice cuánto instancia un anillo mientras ajustás. Desde código: `preset(LOW | MEDIUM | HIGH)`, `apply_preset()`, `blades_in_ring()`, `describe()`.

`field.stats` (GrassStats) cuenta lo que se dibuja ahora:
- celdas y hojas, en total y a la vista;
- las hojas a la vista de cada tipo;
- las draw calls (una por tipo por celda a la vista: un tipo agregado a un look suma una draw por celda donde crece).

Las hojas son instancias, así que su shader de vértices corre aunque después el shader las ralee; las que están a la vista son las que paga la GPU.

## Cambios suaves

Ningún cambio con la distancia o en el juego es un escalón:

- **Densidad:** una hoja se va cuando su rango pasa la densidad. Es la misma hoja en cada tier, así menos hojas nunca saltan, y las que quedan se ensanchan.
- **Segmentos:** antes de que una celda pase a una malla con la mitad, cada fila que le falta a la malla más gruesa ya se mezcló con sus vecinas.
- **El borde:** las hojas se acortan hasta nada en el radio.
- **Color a distancia:** las hojas se desvanecen a un color entre el del suelo y el del pasto (`GrassLook.average_color()`). El suelo del juego se desvanece al mismo, y toma el color del pasto bajo las hojas dibujadas, así el pasto y el suelo se encuentran sin costura, cerca y lejos.
- **El viento:** se lleva y se mezcla, nunca se reinicia.
- **Pintar:** la caída y el ruido de un pincel dan bordes suaves e irregulares; el pasto pisado se vuelve a levantar en `trample_recover`.

## Claros y pisoteo

- **Por grupo:** `clearings`, una lista de `GrassClearing` {group, radius, soft}. Nada de pasto a menos de `radius` de cada nodo del grupo, volviendo a completo en `soft`. Los nodos se vuelven a leer cada medio segundo, así un edificio puesto en el juego despeja su suelo.
- **A mano:** un nodo `GrassClear3D` con `radius` y `soft`, que se arrastran con sus asas en la vista 3D. Su señal `changed` le avisa a cualquier otra cosa que lo siga (la flora propia del juego).
- **Los dos** cuentan juntos, hasta 48 claros.
- **Pisoteo:** los nodos de `trample_group` cerca del campo doblan el pasto hacia afuera. Cada uno tiene `trample_radius` de ancho, o su propio `grass_trample_radius` (propiedad o meta). Con `trample_recover` (s), cada uno deja un rastro que se desvanece, así el pasto se levanta despacio detrás de él. Un cuerpo quieto mantiene su lugar aplastado. Primero los cuerpos, después los puntos de rastro más frescos, hasta 48 marcas.

## Manchas (`GrassStainMap3D`)

Algo cae al pasto y lo mancha: las hojas de ese lugar toman su color y el suelo de abajo también, en el mismo sitio y sin costura. La mancha se queda con cada hoja cuando la mueve el viento o la pisan.

1. **Agregá un `GrassStainMap3D`** al mundo y dale en `size_m` el área donde puede caer algo (la vista 3D la dibuja).
2. **Sumá la última línea** al shader del suelo del juego, al final de `fragment()`:

   ```glsl
   grasskit_ground_stain(world_position.xz, ALBEDO, ROUGHNESS, SPECULAR);
   ```
3. **Manchá:**

   ```gdscript
   const PAINT := preload("res://addons/grass_kit/stains/paint.tres")

   stains.stain(PAINT, where, 0.7)                       # una mancha de 0,7 m de radio
   stains.stain(PAINT, where, 0.5, 1.0, direction)       # una salpicadura larga, hacia direction
   stains.pool(PAINT, where, 1.2, 5.0)                   # un charco que crece durante 5 s
   stains.clear()                                        # todo limpio, de una vez
   ```

**La sustancia es un `GrassStain`** (un `.tres` por sustancia). En `stains/` hay cinco para empezar: `paint`, `blood`, `oil`, `snow`, `mud`. Un valor que cambia en el inspector se ve en el momento en todas sus manchas.

| Valor | Qué hace |
|---|---|
| `color` | Su color. Reemplaza al de la hoja, también a la luz que la atraviesa: rojo sobre verde queda rojo, no marrón. |
| `thick_shade` | Cuánto más oscura es donde hay mucha: el centro, y donde se juntan varias. |
| `climb` | Hasta dónde sube por la hoja: 1 hasta la punta, 0,3 solo el pie. Con una cámara baja se ve la mitad de arriba del pasto, así que una mancha que no sube queda escondida. |
| `wet`, `dry_s`, `dry_shade` | Cuánto brilla fresca, en cuánto tiempo se seca (0 = nunca) y cuánto más oscura queda seca. |
| `ragged`, `drops` | Lo irregular del borde y las gotas sueltas de alrededor. |
| `shape_texture` | Una silueta tuya en vez de la del kit: blanco donde mancha. |
| `stay_s`, `fade_s` | Cuándo empieza a irse y en cuánto tiempo. Con `stay_s` 0 queda para siempre. |

- **Se acumulan.** Una mancha nueva queda encima de las anteriores, y conviven hasta 16 sustancias. `max_stains` es el tope: al pasarlo se va la más vieja.
- **La misma llamada da la misma mancha.** El giro y el borde salen de la posición y el radio; el kit no usa azar. En un juego en red alcanza con mandar los datos de la llamada.
- **`strength`** (0 a 1) es cuánto cubre. Con menos, algunas hojas quedan limpias, en vez de teñirse todas a medias. Por debajo de 0,3 casi no se ve.
- **`along`** estira la mancha para ese lado `along.length()` veces más que una redonda: pasale una dirección (`velocity.normalized()`), no una velocidad. Con una silueta propia, el lado derecho de la imagen apunta hacia ahí.
- **Para probar sin correr el juego:** los botones **Stain**, **Long stain**, **Pool** y **Clear** del inspector manchan con `try_stain`. Nada de eso se guarda en la escena.
- **Los datos:** `stains.marks` (`GrassStainMarks`) tiene lo que hay en el suelo ahora.

**Cómo funciona.** El nodo dibuja las manchas en una textura chica (`texel_m` metros por texel) solo cuando cae una o mientras alguna crece, se seca o se va; el resto del tiempo no hace nada. Las hojas la leen una vez, en su raíz. Sin manchas nadie lee la textura y el pasto se ve igual que sin el nodo.

**Límites:**
- un `GrassStainMap3D` por mundo: los shaders leen un solo mapa;
- el mapa no pasa de 2048 texels por lado: en un área más grande, cada texel cubre más;
- fuera del área no hay manchas, y una que la cruza se corta en el borde: dejá lugar alrededor de donde cae todo;
- es un mapa visto desde arriba: en un puente sobre el pasto, la mancha sale en los dos;
- en el renderer Mobile lo mojado brilla menos (la luz se calcula con media precisión, y una hoja más lisa de espaldas al sol saldría negra);
- un tipo de hoja con su propio shader las toma si incluye `grass_body.gdshaderinc`; los demás objetos no se manchan.

## Rendimiento

El pasto cuesta por hoja instanciada: en un shader de vértices cada vértice de una hoja vuelve a hacer el trabajo de la hoja. Los píxeles importan poco; renderizar con la cuarta parte de los píxeles ahorró menos del 10 % acá.

Lo que lo mantiene bajo:

- **Mallas:** un MultiMesh por tier y tipo, compartido por todas las celdas, y un material por tipo.
- **Celdas:** cruzar una celda solo mueve nodos, y los límites de cada celda se ajustan a su suelo, así el renderer descarta las celdas fuera de vista.
- **Lo despintado no cuesta nada:** una celda donde el mapa de densidad está vacío no dibuja nada, y un tipo que crece por un mapa solo dibuja en las celdas donde está pintado. En el ejemplo, las manchas de flores cuestan 31 draws en vez de 46.
- **Lo más barato primero:** el shader decide si dibuja una hoja con la distancia y el rango, después una lectura del suelo. Solo las hojas que quedan hacen las matas, el viento y el pisoteo. Una hoja que no se dibuja colapsa a un punto.
- **Sin discard:** las hojas son opacas y de dos caras, y solo los tipos con `alpha_scissor` hacen discard.

**Medido** en una Mac M4 a 1280×720, renderer Compatibility, vsync apagado, en el ejemplo. La calidad MEDIUM instancia unas 200 000 hojas, 175 000 a la vista:

| Qué | Costo |
|---|---|
| El pasto | unos 5,4 ms por cuadro |
| Las sombras del sol sobre él | unos 1,1 ms de eso |
| Las matas | 0,4 ms |
| Cuatro segmentos contra uno | 1,4 ms |

**Qué ajustar:**
- el costo escala con `density` y `radius`, así que un preset es la primera perilla;
- `cast_shadows` queda apagado, y `gi_mode` en Disabled;
- un tipo de hoja suma una draw por celda donde crece;
- la malla propia de un tipo con niveles de detalle pasa antes a ellos con un `lod_bias` más bajo.

Con un depth prepass (Forward+) el shader de vértices de cada hoja corre dos veces; un juego con mucho pasto puede medir con `rendering/driver/depth_prepass/enable` apagado.

**WebGL y la web.** Nada usa `instance uniform`, que WebGL limita: las hojas leen custom data del MultiMesh y uniforms del material (un test lo chequea). El shader de las hojas lee 10 texturas; WebGL 2 garantiza 16 y Godot usa algunas para sí.

**No se dibuja nada headless ni en un servidor dedicado.** `can_draw()` lo dice, y los tests ponen `GrassField3D.draw_anywhere`.

## Tips y recomendaciones

- **Empezá por el editor.** Agregá el campo, dejá que se arme solo, apretá **Bake ground**, pintá y guardá. Hornear al arrancar (como el ejemplo mínimo) sirve para un suelo que el juego genera; para un nivel hecho a mano, el suelo horneado en su archivo arranca más rápido.
- **El suelo del juego con `grass_ground.gdshaderinc`.** Es lo que más se nota: sin eso, donde termina el pasto dibujado (a `radius` de la cámara) se ve un borde contra el color propio del suelo.
- **El área del suelo cubre el piso.** Afuera del área no crece pasto; **Fit area to the colliders** la ajusta a los colliders de la escena.
- **El costo es la calidad.** `density` y `radius` son las primeras perillas; leé la línea **cost** del inspector mientras las cambiás, y `field.stats` en el juego. `cast_shadows` queda apagado; `gi_mode` queda en Disabled, y los emisores de las partículas de viento también están en Disabled.
- **Un look es un `.tres`.** Cambiar de look en el juego son solo uniforms; agregar un tipo de hoja a un look suma una draw por celda donde crece.
- **Lo que el juego cambia, avisalo.** Un cráter o un edificio nuevo: `field.ground_changed(position, radius)` (solo esas celdas). Quemar o cortar pasto: `ground.paint(...)` con un `GrassBrush`.
- **Capas de render.** Lo que no es suelo (unidades, campamentos) va en otra capa que `ground.color_layers`, así **Bake ground colour** ve solo el suelo.
- **Un campo por mundo.** Los globales de shader de GrassKit los escribe un solo campo.

## De dónde salen las ideas

La charla del pasto de Ghost of Tsushima (Eric Wohllaib, GDC 2021) y sus análisis dieron forma a casi todo el render:
- hojas Bézier con inclinación y curva;
- matas de Voronoi que ponen altura, tono e inclinación;
- un solo viento de ruido desplazado, compartido por todo, más un vaivén por hoja;
- hojas que caen y se ensanchan con la distancia, y vértices de LOD de la hoja del kit mezclados antes de un cambio;
- engrosado en espacio de vista y normales redondeadas que tienden a una común a lo lejos;
- suelo lejano que toma el color del pasto.

El pigmento desde el color del suelo sigue a The Witcher 3. Breath of the Wild no tiene una fuente técnica pública; su aspecto (colores planos de base a punta, matas, olas de viento que se leen de lejos) es la referencia de los valores por defecto.

Las herramientas del editor siguen lo que la gente ya conoce de otras:
- las teclas de Terrain3D y su barra de ajustes bajo la vista;
- mapas de densidad pintados por tipo, como la pintura de detalles de Unity y las capas de detalle de HTerrain, con el Shift y el Ctrl de Unity;
- los pinceles de pintar y borrar de Spatial Gardener;
- un pincel que pinta hacia un valor objetivo, como la densidad de pintura del follaje de Unreal.

## Tests

```bash
godot --headless --path grasskit_lab --script res://addons/grass_kit/tests/grass_test_runner.gd
```

El resultado es `GRASSKIT TESTS PASS (n)`. Los tests cubren:

- **la calidad**: la curva de densidad, tiers que son prefijos, presets (y sus botones), la cuenta del anillo;
- **las celdas y las hojas**:
  - el anillo cubre su círculo;
  - el patrón compartido se reparte parejo en cualquier prefijo, y cada tier es un prefijo de él;
  - los tipos se reparten las hojas por peso, y un tipo que crece por un mapa suma las suyas;
  - los segmentos se reducen a la mitad y se mezclan donde una celda puede cambiar;
- **el suelo**:
  - plano;
  - escrito desde los datos del juego (una función, o una imagen, y cuánto más rápida es la imagen);
  - horneado desde los colliders, y vuelto a hornear en una parte;
  - raíces a menos de 5 cm del suelo exacto a 30° y 60°;
  - cambios en un cuadro subidos una vez;
  - el costo del horneado;
  - un rayo que lo encuentra;
  - el pasto ralo que se corta, la sombra que deja en el suelo y el color sacado de un suelo por capas;
- **pintar**:
  - un toque y su caída;
  - borrar, suavizar, y un ruido que es el mismo cada vez;
  - color aplicado encima y destapado;
  - un mapa hecho en el primer toque;
  - una textura hecha en otro lado copiada, nunca cambiada;
  - mapas guardados dentro del suelo;
  - un trazo que se devuelve;
  - llenar, limpiar, importar y exportar;
  - el área cambiada de tamaño dejando lo pintado en su lugar;
- **el campo**:
  - celdas que siguen a la cámara sin mallas nuevas, y límites que se ajustan al suelo;
  - las cuentas y las draws por tipo, enabled apagado;
  - un look nuevo sin reconstruir, tipos de hoja con sus shaders;
  - una parte del suelo que cambió;
  - claros, pisoteo, el ancho propio de cada cuerpo, pasto pisado que se vuelve a levantar;
  - dónde se centra el anillo, un tamaño pintado;
  - el mapa pintado de un tipo llegando a sus hojas, y celdas despintadas que no dibujan nada;
  - el suelo bajo el pasto;
  - armado solo, ajustado a los colliders;
  - el viento (compartido, suave, congelado, detenido por la pausa);
  - nada headless;
- **los looks listos**, el `changed` de un claro;
- **la copa**: qué materiales dibujan una copa (también el shader propio de un juego), la caja de una superficie o de toda la malla (toda la malla es la suma de sus superficies), escribir y sacar la copa, una copa plana con profundidad, una caja con un lado en cero como ninguna copa, `material_override`, el material de una superficie y el de la malla, un MultiMesh; un árbol de varios nodos ajustado desde su raíz, partido en dos objetos (una copa), dos del mismo modelo en otro lugar y otra escala (la misma copa) y dos modelos con un material (no se toca); dónde están las hojas (un nodo `top_level`, y el mismo nodo de vuelta en el lugar de su padre); la copa leída antes del viento; las tarjetas del ejemplo con el frente del lado de su normal;
- **la copa por masas**: cada hoja mira hacia afuera de su masa, adentro llega menos luz que arriba, y las tarjetas muestran el frente hacia afuera; la malla de origen no cambia, hornear dos veces da lo mismo, y hornear lo horneado también; lo que conserva (el tronco, materiales, nombres, canales propios, niveles de detalle, colores); triángulos sin índice y una copa de una sola pieza; un nodo con mallas y materiales compartidos, un MultiMesh, un StandardMaterial3D, y un material con `bend_from_color` que no se toca; **Fit** después de hornear; cuánto tarda una copa de 8.000 triángulos;
- **las manchas**:
  - los mismos datos dan la misma mancha, y a 10 cm otra;
  - el tope saca la más vieja, y hasta 16 sustancias;
  - un charco que crece y se detiene, una que se seca y se va;
  - lo que recibe el MultiMesh (el estirado, el giro sin espejar);
  - se dibujan solo cuando algo cambia, y nada headless;
  - los botones del inspector, y ninguna mancha guardada en la escena;
- **ningún instance uniform** en los shaders, y 10 texturas en el de las hojas;
- **un suelo pintado en el juego se libera** como cualquier recurso;
- **los cinco ejemplos, de punta a punta** (`wind_3d` con sus copas y la tecla C, `stains_3d` con el mouse, `crown_3d` con sus cuatro copas y Espacio).

Un test que corta con un error de script, o que no llega a chequear nada, falla.

Las herramientas del editor tienen su propio chequeo en un editor real, usadas como las usa una persona:
- **el pasto y el suelo:**
  - el pasto alrededor de la cámara de la vista 3D;
  - el aviso de suelo plano;
  - Bake ground, su archivo y su deshacer;
- **pintar:**
  - seleccionar el campo muestra la barra; los sliders ajustan el pincel;
  - el pincel apunta donde está el mouse, el pasto lo sigue, y un clic pinta en vez de seleccionar;
  - Ctrl + arrastrar borra;
  - el trazo se deshace y se rehace, igual que el mapa que crea un primer trazo;
  - `]` agranda el pincel;
  - guardar la escena conserva el mapa;
- **el menú:**
  - el pincel Kind le pone nombre a un tipo y pinta dónde crece;
  - Fill y Clear, y su deshacer;
- **las asas:**
  - el lado del área arrastrado hacia adentro y hacia afuera, el sendero pintado quedando donde estaba, la parte nueva horneada, deshecho;
  - el radio de un claro;
- **el armado:** un campo nuevo se arma solo, se ajusta a las lomas y hornea; el botón Low de la calidad se deshace;
- **la copa:** un árbol con un material de copa tiene **Fit crown** (una malla sin él, no); el botón ajusta la copa a las hojas, se deshace, se rehace y se guarda en el archivo del material; la copa se dibuja mientras el árbol está seleccionado.
- **un `.glb`:** un modelo exportado con su material de hojas, importado con **Use External** hacia un material de copa e instanciado: **Fit crown** en la raíz de la instancia ajusta las hojas de adentro y dibuja sus anillos, en su color y por delante de las hojas (no en el gris que el editor les da a los nodos de una instancia). Al deshacer, el inspector dice que no hay copa y los anillos se van; se rehace y se guarda en el archivo del material. Un material de copa adentro del `.glb` y otro guardado adentro de una escena de árbol instanciada no se tocan, y el inspector dice por qué.
- **un material adentro de una malla:** un `.tres` de malla con su material de copa adentro se ajusta y se guarda en el archivo de la malla.
- **dos árboles seleccionados juntos** tienen un solo **Fit crown**.

```bash
GRASSKIT_EDITOR_CHECK=1 godot --headless --editor --path grasskit_lab
```

Imprime `EDITOR CHECK PASS`. Los shaders en sí (la hoja, la recortada, el suelo del ejemplo) y el círculo del pincel y el mapa superpuesto se chequean en una ventana, en Forward+ y Compatibility, corriendo el ejemplo y el editor.

El horneado del color del suelo renderiza, así que tiene su propio chequeo en una ventana:

```bash
godot --path grasskit_lab --script res://checks/bake_color_check.gd
godot --rendering-method gl_compatibility --path grasskit_lab --script res://checks/bake_color_check.gd
```

Chequea el tamaño de la imagen, tierra en el sendero pintado, el color bajo el pasto en la pradera, que no tenga hojas, y el mapa guardado en el suelo. Imprime `BAKE COLOR CHECK PASS`.

La copa se chequea en una ventana, en cada renderer:

```bash
godot --path grasskit_lab --script res://checks/crown_check.gd
godot --rendering-method gl_compatibility --path grasskit_lab --script res://checks/crown_check.gd
godot --rendering-method mobile --path grasskit_lab --script res://checks/crown_check.gd
```

- Una tarjeta que muestra el frente y otra que muestra el dorso, en el mismo lugar de una copa, se iluminan igual.
- Dos tarjetas en el borde de la copa, inclinadas al revés (una le muestra a la cámara un lado que mira hacia adentro de la copa, la otra uno que mira hacia afuera), con `crown_soften` 0,5 y la luz de costado: se iluminan igual. Sin copa, no.
- Una hoja de adentro y una del borde se tiñen con `crown_inner` contra `crown_outer`, en lineal.
- Una tarjeta que se mueve después de leer la copa (como mueve el viento una hoja) conserva la luz de donde reposa; leída después de moverse, cambia: lo que haría una copa que se meciera.
- La copa de tarjetas del ejemplo, con una luz de costado: tarjeta por tarjeta, la mitad lejos del sol sale más clara (Godot gira cada tarjeta hacia la cámara); como un volumen, la mitad del sol es la clara y la luz salta menos entre tarjetas.

Imprime `CROWN CHECK PASS`. Con `CROWN_SHOTS=<carpeta>` guarda el ejemplo tarjeta por tarjeta (`crown_before.png`) y como un volumen (`crown_after.png`).

Las manchas se chequean en una ventana, en cada renderer:

```bash
godot --path grasskit_lab --script res://checks/stain_check.gd
godot --rendering-method gl_compatibility --path grasskit_lab --script res://checks/stain_check.gd
godot --rendering-method mobile --path grasskit_lab --script res://checks/stain_check.gd
```

- Sobre suelo pelado, una mancha da el mismo color que un material de ese color con la misma luz.
- En el pasto, el medio de la mancha toma su color y afuera no cambia ningún píxel; una larga queda delante de donde cayó.
- Con otro `texel_m`, o el nodo en otro lugar, la mancha sigue donde estaba.
- `clear()` devuelve el cuadro de antes de la primera, píxel por píxel.

Imprime `STAIN CHECK PASS`. Con `STAIN_PNG=<carpeta>` guarda los cuadros y el ejemplo con cada sustancia de `stains/` (`stains.png`).

## Lo que no está en el kit

Son del juego:

- qué significa el pasto para el juego (esconder unidades, frenarlas);
- su terreno, y cuándo cambia;
- su clima, que pone el viento;
- qué mancha, dónde cae y de qué tamaño, y cuándo se limpia;
- el menú de opciones que pone la calidad.
