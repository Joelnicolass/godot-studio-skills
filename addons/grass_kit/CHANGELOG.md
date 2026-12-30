# Changelog de GrassKit

## 0.12.0

- **Una ola que corre por el suelo:** `GrassWind.show_wave(center, radius, speed, height, width, leans)` levanta el pasto y todo lo que se mece con el kit donde está la cresta, y lo dobla a su paso. Se llama en cada cuadro mientras corre. Termina con `height` en 0, o sola un instante después de la última llamada: un nivel que se deja a mitad de camino no le pasa la ola al siguiente. Un shader propio la lee con `grasskit_wave_offset(xz, above)`, de `field/grass_wind.gdshaderinc`.
- **Uniforms globales nuevos:** `grasskit_wave` y `grasskit_wave_shape`. El plugin los agrega solo.
- **Tests:** 104.

Nada que actualizar en tu proyecto.

## 0.11.0

- **`sharp_in_wind`**, en `GrassQuality` (el pasto) y en `GrassSway` (sus `materials`): prendido, como hasta ahora, lo que mueve el viento se ve nítido con TAA, FSR 2 y MetalFX. Apagado, Godot calcula cada vértice una sola vez y queda una estela suave en las ráfagas. Se puede cambiar en el juego, para un menú de opciones gráficas.
  Sirve para los shaders del kit y para los propios con el vaivén del kit, estén en un archivo o adentro de una escena. Solo cambia algo en Forward+.
- **Tests:** 102.

Nada que actualizar en tu proyecto.

## 0.10.1

- **La espiga de `silvergrass` pesa la mitad** (`looks/seed_head.obj`: 148 vértices en lugar de 232), con las mismas semillas.
- **El vaivén de las ramas se calcula sin ángulos** (`grass_sway.gdshaderinc`): el mismo movimiento con menos cuentas por vértice.
- El README cuenta cuándo conviene no nombrar `TIME` en un shader propio.

Nada que actualizar en tu proyecto.

## 0.10.0

- **Viento nítido con TAA, FSR 2 y MetalFX.** El pasto, los árboles y las plantas que mueve el viento le dicen al renderer dónde estaban en el cuadro anterior, y dejan de verse con estela en una tormenta. `GrassClock` lleva el `TIME` de los shaders del lado de los scripts, y el global nuevo `grasskit_wind_flow` lo reparte. No hay nada que prender. Solo trabaja en Forward+, donde existen esos suavizados.
- **`grasskit_leaf_sway()`** en `grass_sway.gdshaderinc`: cada tarjeta de hojas se sacude alrededor del punto de la rama donde nace, con su propio ritmo. Uniforms `leaf_shake` y `leaf_shake_hz`.
- **`GrassSway.branch_sway`, `branch_hz` y `branch_reach_m`**: el movimiento de las ramas en un solo lugar para todos los `materials`, así la madera de una rama no se separa de sus hojas.
- **Arreglo:** el movimiento de las ramas tenía una costura detrás del tronco, donde dos hojas vecinas iban para lados opuestos.
- **Tests:** 99.

Qué actualizar: abrí el proyecto una vez en el editor, para que el plugin agregue `grasskit_wind_flow` a Project Settings. En un shader propio que use el viento del kit, sumá `float now = TIME;` en su `vertex()`; sin esa línea anda como antes, con estela si usás TAA o MetalFX.

## 0.9.0

- **Look `silvergrass`**: pasto alto y fino que se dobla en masa y ondea con el viento, con espigas entre las hojas. La espiga es `looks/seed_head.obj` (la hace `tools/make_seed_head.py`) y sirve en cualquier otro look, como un `GrassMesh`.
- **`GrassGround.sparse_cut`**: donde el pasto ralea, lo corta antes, para que no queden hojas solas sobre la tierra, que parecen palitos. Una celda que queda sin pasto tampoco se dibuja.
- **`GrassGround.set_layer_colors(weights, colors)`**: el color de la raíz sale de un suelo hecho por capas (un splat map), y así el pasto nace del color de la tierra de cada lugar. `GrassGround.mean_color(texture)` da el color de cada capa.
- **`GrassGround.shade_image()`**: la sombra de contacto del pasto como una imagen, para un suelo que no puede incluir `grass_ground.gdshaderinc`.
- **Tests:** 96.

Qué actualizar: nada. `sparse_cut` está en 0 por defecto y los looks de antes se ven igual.

## 0.8.0

- **Copas por masas de hojas.** Cada masa de hojas de un árbol tiene su lado de luz y su sombra, en vez de toda la copa como una bola. Queda horneado en la malla:
  - Botón **Bake crown** en el inspector, con el tamaño de una masa en metros al lado. Guarda la malla nueva en un archivo junto a la escena, la pone en el árbol y prende `crown_baked` en su material, en un paso del historial. La malla importada no se toca.
  - `GrassCrown.bake_node(node, clump_m)` y `GrassCrown.bake(mesh, clump_m, surfaces)`: lo mismo desde código. La misma malla da siempre la misma copa.
  - `editor/grass_crown_import.gd`: un Import Script que hornea un `.glb` al importarlo, para todas sus copias.
  - Como la copa está en la malla, muchos modelos comparten un material, y también sirve con un StandardMaterial3D (con un límite que cuenta el README).
- **`sway_leaves_backlit.gdshader`**: las hojas de `sway_leaves.gdshader` con la luz que las atraviesa (`leaf_through`) y la del cielo según hacia dónde miran (`leaf_sky`). Las dos funciones están en `grass_leaf_light.gdshaderinc`, para el shader del juego.
- `crown_baked`, `grasskit_crown_sides()` y `grasskit_crown_shade()` en `grass_crown.gdshaderinc`.
- **Ejemplo `crown_3d`:** el mismo árbol tarjeta por tarjeta, como una bola, por masas y por masas a contraluz.
- **Tests:** 93.

Qué actualizar: nada. `crown_baked` está apagado por defecto, y `sway_leaves.gdshader` se ve igual que en 0.7.0. Su código pasó a `sway_leaves_body.gdshaderinc`: si tenías una copia modificada del shader, sigue andando como estaba. Para que tu copia, o tu shader propio, lea una copa horneada, sumale las dos líneas que están en el README.

## 0.7.0

- **Manchas en el pasto.** Pintura, sangre, aceite, nieve, barro o lo que derrame el juego cae en un punto y tiñe las hojas y el suelo de ese lugar, sin costura entre los dos:
  - `GrassStainMap3D` (nodo): `stain(kind, at, radius_m, strength, along)` mancha, `pool(kind, at, radius_m, grow_s)` deja un charco que crece, `clear()` limpia todo de una vez. `size_m` es el área donde puede caer algo, `texel_m` el detalle y `max_stains` el tope (al pasarlo se va la más vieja).
  - `GrassStain` (Resource): una sustancia. Color, cuánto oscurece donde hay mucha, hasta dónde sube por la hoja, humedad, secado, borde irregular, gotas sueltas, una silueta propia y cuánto dura. Seca y desvanecida son opcionales: por defecto queda para siempre. Hay cinco listas en `stains/`: `paint`, `blood`, `oil`, `snow`, `mud`.
  - `GrassStainMarks`: las manchas como datos, sin nodos (`stains.marks`). El borde y el giro de cada una salen de su posición y su radio, así los mismos datos dan lo mismo en todas las máquinas.
  - `grasskit_ground_stain(xz, ALBEDO, ROUGHNESS, SPECULAR)` en `grass_ground.gdshaderinc`: la misma mancha en el suelo del juego.
  - El color reemplaza al de la hoja, también a la luz que la atraviesa, así rojo sobre verde queda rojo. Donde la mancha es fina, unas hojas la llevan entera y otras no.
  - Una mancha pedida antes de que el nodo esté listo (desde el `_ready()` de un nodo anterior) se dibuja en cuanto lo está.
  - Botones **Stain**, **Long stain**, **Pool** y **Clear** en el inspector, para probar sin correr el juego. No se guarda nada en la escena.
  - Se dibuja en un mapa chico solo cuando algo cambia. Forward+, Mobile y Compatibility (WebGL 2), sin instance uniform; suma una textura al shader de las hojas (10). En Mobile lo mojado brilla menos: ese renderer calcula la luz con media precisión, y una hoja más lisa de espaldas al sol saldría negra. Nada headless ni en un servidor dedicado.
- **Ejemplo `stains_3d`:** clic mancha, arrastrar salpica, Shift + clic deja un charco.
- `grasskit_srgb_to_linear()` en `grass_color.gdshaderinc`.
- **Tests:** 84.

Qué actualizar:
- **Dos uniforms globales de shader nuevos**, `grasskit_stain_map` y `grasskit_stain_area`. Con el plugin habilitado se agregan solos a `project.godot` al abrir el editor. Si faltan, los nodos del kit los declaran al arrancar; solo un suelo que incluye `grass_ground.gdshaderinc` en una escena sin ningún nodo de GrassKit avisa que no los encuentra.
- Para que el suelo se manche igual que las hojas, sumá la línea de `grasskit_ground_stain()` al final de su `fragment()`.
- Sin un `GrassStainMap3D` en la escena, el pasto se ve igual que en 0.6.1.

## 0.6.1

- El README dice cómo evitar que los recortes finos (agujas de pino, helechos) desaparezcan de lejos, con la opción de importación que agrega Godot 4.8.
- `Image.create_empty` en lugar de `Image.create`, que Godot marca como obsoleto.

Qué actualizar: nada.

## 0.6.0

- **El pasto fuera de la iluminación global** (pedido en el lab de la pradera, con SDFGI). `GrassQuality.gi_mode` (un `GeometryInstance3D.GIMode`, al lado de `cast_shadows`) fija cómo toman las hojas SDFGI, VoxelGI y LightmapGI; lo toma cada celda, también las que se crean después, y un cambio rearma las celdas. **Disabled por defecto:** hasta 0.5.0 las celdas eran Static, el default del motor, así que SDFGI o el horneado de un VoxelGI podían tomar celdas que aparecen y desaparecen con la cámara. Con SDFGI o un VoxelGI las hojas igual reciben su luz; con un LightmapGI, Dynamic las ilumina con sus sondas. Static devuelve el comportamiento de antes. `apply_preset()` y los botones de presets no lo tocan.
- Las partículas de viento (`wind/wind_particles.tscn`): el `gi_mode` de cada emisor está en Disabled.
- **La malla propia de un tipo pasa antes a sus niveles de detalle, como opción** (pedido en el lab de la pradera). `GrassQuality.lod_bias` es el `lod_bias` de un `GeometryInstance3D` para cada celda, también las que se crean después, y un cambio rearma las celdas: más bajo pasa antes a los niveles más gruesos, más alto después. 1 por defecto, el de Godot, así que nada cambia. Godot elige el nivel por el tamaño propio de la malla, no por la altura de hoja a la que la dibuja el kit, así que una malla hecha más alta que sus hojas mantenía el detalle demasiado lejos; la altura de hoja dividida por la altura de la malla da lo que Godot elige para una malla hecha del tamaño de la hoja. Cada celda toma un nivel para todas sus hojas de un tipo y cambia entera, sin mezcla. Solo una malla con niveles de detalle tiene alguno (**Generate LODs** al importar, prendido por defecto); la hoja del kit no tiene. Nunca baja de 0, que Godot rechaza. `apply_preset()` y los botones de presets no lo tocan.

## 0.5.0

- **Las hojas salen del suelo** (pedido en el lab de la pradera). La raíz de una hoja lleva el color del suelo y se funde en su propio color hacia arriba, así el pasto crece desde el suelo en vez de estar parado encima:
  - `ground_tint` ahora pone el color del suelo **sobre** el color y la textura de la hoja. Antes una hoja con textura la multiplicaba por el color del suelo, y su raíz nunca se veía como el suelo. Con 1 la raíz es del color del suelo.
  - `ground_reach` (nuevo, 1 por defecto): hasta dónde sube el color del suelo por la hoja antes de dejarle paso al de la hoja. 1 se desvanece a lo largo de toda la hoja, como antes; 0,3 es un degradé corto en la raíz.
  - Con **Bake ground colour** la raíz toma el color que muestra el suelo justo ahí.
- **El suelo bajo el pasto en su sombra.** `under_shade` (nuevo, 0 por defecto): qué tan oscuro deja la sombra de las hojas al suelo del juego de abajo (`grasskit_ground_color()`), como el fondo de un césped. La tierra al sol entre las hojas deja de leerse como claros pelados. `root_shade` solo suma la sombra que pasa de esta, así una raíz sobre ese suelo no se sombrea dos veces. Después de cambiarlo, horneá otra vez el color del suelo.
- **El pasto sombrea su propio fondo, como lo hace la oclusión ambiental** (pedido en el lab de la pradera). `root_shade` oscurecía cada hoja desde su raíz hasta su punta. Ahora un punto de una hoja se sombrea según qué tan alto está contra la altura del pasto ahí (la altura del look y el mapa de tamaño): más oscuro junto al suelo, nada arriba del pasto, y menos donde el pasto crece ralo. Una hoja corta bajo pasto alto queda en su sombra, y una hoja sola en pasto ralo queda iluminada. El `under_shade` del suelo también se aclara donde el pasto crece ralo, así sigue encontrándose con las raíces.
- **Arreglo: `root_shade`, `gust_lighten` y `color_variation` llegan a todas las hojas.** Se mezclaban con la paleta del look, así un tipo con textura y un `palette` bajo recibía solo esa parte: una hoja de foto con palette 0,3 tenía el 30 % de la sombra de su raíz.
- **Hojas que no se ven solas ni rígidas.** Valores nuevos del look bajo **Advanced** en el inspector (Shape y Wind), todos en 0 por defecto (el pasto se ve como antes); todos juntos hacen que el pasto se vea desprolijo:
  - `clump_pull`: las hojas se juntan hacia el centro de su mata y crecen parecidas en altura, así se leen como matas;
  - `lean_variation`: la inclinación en reposo cambia de una hoja a otra;
  - `droop`: la punta de una hoja larga cae por su propio peso;
  - `twist`: el lado plano de una hoja gira, al azar, lejos de hacia donde se inclina;
  - `wind_variation`: cada hoja toma un poco más o un poco menos el viento, así una ráfaga no peina el pasto para un solo lado.
- **`grasskit_under_cover(xz, grass_here)`** en `grass_ground.gdshaderinc`: cuánto tapan el suelo del juego ahí las hojas dibujadas (1 debajo de ellas, 0 donde ya se desvanecieron al color lejano). El suelo del juego apaga con eso lo que las hojas esconderían, como el brillo de la tierra contra un sol bajo y el relieve de su normal map.
- **Tests:** 68. El chequeo del horneado del color del suelo pasa en Forward+, Compatibility y Mobile.

Lo que se ve distinto en tu pasto:
- Una hoja con textura y `ground_tint` mayor que 0, en la raíz: ahora lleva el color del suelo en vez de la textura teñida por él. Para dejarla más cerca de antes, bajá `ground_tint`. Con `ground_reach` 1 y `under_shade` 0 se ve como antes.
- La sombra del pasto: ahora sigue la altura sobre el suelo, no el largo de cada hoja, y un tipo con textura y un `palette` menor que 1 ahora recibe entero `root_shade`, `gust_lighten` y `color_variation`. Si ese pasto queda más oscuro o más moteado de lo que querés, bajá esos tres.

## 0.4.0

- **La copa de un árbol como un solo volumen** (pedido de Agsy), para árboles cuya copa son tarjetas de hojas. Antes cada tarjeta se iluminaba por su cuenta y la copa se veía moteada, como hojas sueltas. Ahora toda la copa tiene un lado iluminado y un lado en sombra, como un árbol pintado:
  - la normal de cada tarjeta gira hacia la de una bola que llena la copa (`crown_soften`: 0 cada tarjeta por su cuenta, 1 toda la copa como una bola, el valor por defecto);
  - las hojas de adentro son más oscuras y frías que las del borde (`crown_inner`, `crown_outer`).
  - Los valores por defecto son los que se aprobaron en el runner de Agsy.
  - Sirve para cualquier árbol o arbusto de tarjetas: un modelo propio, uno de un pack o uno armado en código.
  - **En el editor:** seleccioná el árbol y apretá **Fit crown** arriba del inspector. Puede ser su malla (un MeshInstance3D o un MultiMeshInstance3D), la instancia del árbol (un `.glb` o una escena), un nodo que agrupa árboles o varios de estos seleccionados juntos. Mide la caja de las hojas de cada material de copa, en ese nodo y debajo de él, y la escribe en el material (`crown_center`, `crown_size`). Es un paso del historial y se guarda con el material (también si el material está guardado adentro del `.tres` de una malla). Mientras el árbol (o un nodo de arriba) está seleccionado, la vista 3D dibuja la bola de la copa con tres anillos, también en las hojas de adentro de una instancia y en cada árbol de un MultiMesh (los primeros 64).
  - Un árbol partido en varios objetos hace una sola copa por material. Una copa plana recibe la profundidad de su lado más fino.
  - **Fit crown** no toca, y dice por qué:
    - un material cuyas hojas necesitan copas distintas: dos modelos, o las hojas de un modelo en objetos con orígenes distintos (dale a cada uno su propio material, o juntá las hojas en un objeto);
    - un material que vive adentro de otro archivo: un `.glb` importado (dale a las hojas un material propio con **Use External**) u otra escena.
  - **Desde código** (una arboleda armada en código, un script de importación): `GrassCrown.fit_node(node)`, `GrassCrown.fit(material, mesh)`, `GrassCrown.shared_materials(node)`, `GrassCrown.as_crown(box)`.
  - Está en `sway_leaves.gdshader`. Un shader propio del juego incluye `wind/grass_crown.gdshaderinc` (`grasskit_crown_ball()` y `grasskit_crown_spot()` en `vertex()`, cada uno en un varying; `grasskit_crown_normal()` y `grasskit_crown_tint()` en `fragment()`) y puede sumar su propia luz, como la sombra de las nubes.
  - La bola y la profundidad salen de donde reposa cada hoja, antes del viento: la luz no parpadea con el vaivén. `vertex()` pasa cantidades que cambian en línea recta sobre la tarjeta, así se mezclan exactas en una tarjeta de cualquier tamaño.
  - La normal se mezcla en `fragment()`: la cara de atrás de una tarjeta de dos lados recibe la misma luz que la de adelante, y una tarjeta de canto a la bola pasa de un lado al otro sin costura.
  - Solo uniforms del material: corre en Compatibility y WebGL 2, los datos propios del MultiMesh quedan libres, y cada instancia (con cualquier escala, también en un MultiMesh) toma la copa de su modelo.
- **Ejemplo `wind_3d`:** las copas de los árboles ahora son tarjetas de hojas (`leaves.png`), iluminadas como un volumen, y el sol viene de costado. La tecla C muestra la diferencia: tarjeta por tarjeta o una copa.
- **`GrassSway`:** `bend_m` y `height_m` pueden pasar el tope de su slider (4 m y 40 m), para árboles muy altos.
- **Tests:** 67. El chequeo del editor aprieta **Fit crown**, lo deshace, lo rehace y guarda, también en la raíz de un `.glb` importado con **Use External**, en una malla `.tres` con su material adentro y con dos árboles seleccionados. `checks/crown_check.gd` dibuja la copa en una ventana, en Forward+, Compatibility y Mobile.

Nada que actualizar en tu proyecto. Un material de hojas sin `crown_size` se ve igual que antes. Para que una copa de tarjetas se vea como un volumen: un material de hojas por modelo de árbol, y **Fit crown**.

## 0.3.1

- **Los props se ven igual en la web.** `sway_leaves`, `sway_solid` y las partículas de viento (`wind_drift`) ahora tiñen, recolorean, sombrean y suman musgo en lineal, como ya lo hacían las hojas del pasto y el suelo: en Compatibility (el renderer de la web), que toma los colores tal como vienen, las hojas salían más oscuras y la mezcla de su paleta, corrida. Forward+ y Mobile dibujan exactamente como antes. Las colinas del ejemplo hacen lo mismo, y la receta del suelo del README muestra cómo.

Nada que actualizar en tu proyecto. Un shader propio del juego que mezcla o sombrea colores puede usar `grasskit_to_linear()` y `grasskit_from_linear()` de `field/grass_color.gdshaderinc`.

## 0.3.0

- **El viento mueve el resto del mundo** (`addons/grass_kit/wind/`), del runner de Agsy: árboles, arbustos, maíz, flores y alambrados se doblan, se mecen y tiemblan con las ráfagas del pasto, y el polen, las hojas y las estelas van a la deriva con ellas. Un solo viento, sin otro kit.
  - `GrassSway` (Resource): cómo se mueve un tipo de prop (`bend_m` en una ráfaga plena a fuerza 1, `height_m`, `wobble_m`, `wobble_hz`). `prepare(multimesh)` y `write_to(multimesh, i)` lo ponen en cada instancia (así el tronco y las hojas se doblan juntos); sus `materials` (modelos dibujados solos) reciben sus números, también en el editor.
  - `grass_sway.gdshaderinc`: `grasskit_sway(...)` en cuatro capas (la curva con las ráfagas, un vaivén propio, ramas, temblor), para cualquier escala, con tope en `max_lean` de la altura para que una ráfaga nunca rompa la forma. `sway_leaves.gdshader` y `sway_solid.gdshader` listos para usar.
  - `wind_particles.tscn` (polen, hojas, estelas con `wind_drift.gdshader`) para poner debajo de la cámara; su raíz `GrassWindParticles` fija la caja y `amount_ratio`. La caja sigue el rumbo de la cámara, así una cámara que mira hacia abajo no la pierde.
  - `GrassWindTicker` (Node): hace avanzar un viento sin GrassField3D, también en el editor.
  - Ejemplo `examples/wind_3d/`.

Nada que actualizar en tu proyecto. Para pasar el viento propio de los props de un juego al kit: sus shaders incluyen `wind/grass_sway.gdshaderinc`, y sus tipos llevan un `GrassSway`.

## 0.2.3

- **Iconos propios en el editor:** cada nodo y recurso del kit tiene el suyo, del color del kit: se ven en el árbol de escena, en «Agregar nodo» y en el FileSystem. El emblema del kit está en su barra de la vista 3D.

Nada que actualizar en tu proyecto.

## 0.2.2

- **Un suelo pintado en el juego se libera.** `GrassGround` guardaba en una lista estática cada suelo pintado u horneado, para que el editor lo guardara con la escena, también en un juego exportado. Un suelo pintado en el juego (quemar pasto con `ground.paint`) nunca se liberaba, y al salir esa lista hacía caer el proceso (exit 134 en los tests). Ahora solo el editor la lleva, con referencias débiles (`GrassGround.edited_grounds()`, `GrassGround.mark_saved()`).
- **Ejemplo mínimo** `examples/minimal_3d/`: un piso con collider, un campo, el suelo horneado al arrancar, y `floor.gdshader` con `grass_ground.gdshaderinc` para que el piso se encuentre con el pasto lejano. Espacio cambia el look.
- **Tests:** 54. El runner falla un test que corta con un error de script o que no hizo ningún chequeo (antes lo daba por bueno), y el proceso sale con 0.

Nada que actualizar en tu proyecto.

## 0.2.1

- **Hornear el color del suelo** (pedido de Sacrifice): `await field.bake_ground_color()`, o GrassKit ▸ **Bake ground colour** (se deshace).
  - Renderiza el suelo del juego desde arriba como `ground.color_texture`, el color que toman las raíces de las hojas: solo las capas de render del nuevo `ground.color_layers`, sin luz ni niebla, tal como se ve el suelo bajo el pasto dibujado. Mientras tanto se ocultan las hojas del propio campo.
  - `field.ground_bake_view` mantiene esa vista de los globales de shader de GrassKit para un juego que renderiza la suya.
  - `GrassGlobals.write_bake_view(look, ground)` la escribe antes de que dibuje cualquier campo, así un juego nunca escribe él mismo los globales de GrassKit.
- **Los mismos colores en Compatibility.** Compatibility toma los colores `source_color` tal como vienen, mientras que los colores compartidos de GrassKit son lineales. En Compatibility, el suelo bajo el pasto y el color de encuentro de las hojas lejanas salían más oscuros que en Forward+. `field/grass_color.gdshaderinc` los convierte según `CURRENT_RENDERER`, así `grasskit_ground_color()` y las hojas dan ahora un solo color en todos los renderers.
- **Ejemplo:** el caminante y los campamentos están en la capa de render 2, así el horneado del color ve solo las lomas.
- **Tests:** 52; el chequeo del editor (42) hornea desde el menú; `checks/bake_color_check.gd` renderiza el horneado en una ventana (tierra en el sendero, color del pasto en la pradera, en Forward+ y Compatibility).

## 0.2.0

Herramientas para hacerlo a mano, y los arreglos que pidió la migración de Sacrifice.

- **Pinceles en la vista 3D.** Seleccioná un GrassField3D y la vista 3D muestra arriba el menú **GrassKit** y cuatro pinceles, y abajo sus ajustes:
  - **Grass**: dónde crece el pasto;
  - **Height**: qué tan alto;
  - **Colour**: el color del suelo bajo el pasto;
  - **Kind**: dónde crece un tipo de hoja.

  Pintan los mapas del propio suelo, las texturas de las que dibuja el campo.
  - Tamaño, fuerza, caída y ruido (un borde irregular, fijo en el mundo); la presión de un lápiz.
  - Las teclas de Terrain3D: Ctrl (Cmd) borra, Shift suaviza, `[` `]` tamaño, `-` `=` fuerza, Esc baja el pincel.
  - El pasto sigue al pincel, el círculo del pincel se apoya en el suelo, y el mapa se puede mostrar encima.
  - Cada trazo es un paso del historial del editor. Los mapas se guardan dentro del suelo con la escena.
- **El menú.** Hornear el suelo, ajustar el área a los colliders, armar lo que falta; llenar, limpiar, importar o exportar como PNG el mapa del pincel.
- **Asas.** El área del suelo tiene un asa por lado: lo pintado queda donde está y la parte nueva se hornea. Un GrassClear3D tiene asas para su `radius` y su borde `soft`. Cada arrastre se deshace.
- **Deshacer** en Bake ground, los cambios de área, los rellenos, las importaciones, el nombre nuevo de un tipo y los presets de calidad.
- **Armado.** Un GrassField3D agregado en el editor se arma solo: un suelo ajustado a los colliders de la escena, el look meadow, calidad media, un viento. Si la escena ya está guardada, también hornea. Desde código: `set_up()` y `colliders_area()`.
- **GrassQuality.** Botones **Low**, **Medium** y **High**, y una línea de **costo** en vivo en el inspector; `apply_preset()`.
- **Looks.** `looks/`: meadow, autumn, lush, steppe.
- **Mapas pintados.**
  - `GrassMap`: una textura que guarda su imagen pintada y la guarda en el archivo, también headless.
  - Desde código: `GrassBrush`, y `GrassGround.paint()`, `fill_map()`, `clear_map()`, `import_map()`, `export_map()`, `map_region()` / `put_map()`.
  - `kind_maps` por el nuevo `GrassMesh.map_name` de un tipo, así los looks que comparten un nombre hacen crecer sus tipos en los mismos lugares.
  - `paint_texel_size`.
  - El alfa de `color_texture` cubre el color de suelo del look.
- **Los tipos que crecen por un mapa suman sus hojas** en vez de tomar parte de las otras, así pintar flores no ralea nada.
- **Las celdas se saltean lo despintado.** No se dibuja nada donde el mapa de densidad está vacío, y un tipo que crece por un mapa solo donde está pintado (las flores del ejemplo: 31 draws en vez de 46).
- **El suelo bajo el pasto** (pedido de Sacrifice).
  - `grasskit_ground_color()` lleva el suelo del juego al color del pasto bajo las hojas dibujadas, conservando algo de su relieve: `GrassLook.under_grass` y `under_relief`, en el nuevo global `grasskit_under`. De cerca el campo ya no se ve sombreado ni manchado.
  - `grasskit_painted_grass(xz)` (globales `grasskit_density`, `grasskit_area`) deja que el suelo del juego muestre su tierra en un sendero pintado.
- **`trample_recover`** (pedido de Sacrifice): el pasto pisado se vuelve a levantar en esa cantidad de segundos, desde un rastro que se desvanece. Un cuerpo quieto mantiene su lugar aplastado.
- **`GrassClear3D.changed`** (pedido de Sacrifice): se emite cuando cambian `radius` o `soft`.
- **`GrassGround.set_heights_image(image, rect)`** (pedido de Sacrifice): alturas desde una imagen o un PackedFloat32Array. Con 1 millón de texels tarda 0,3 s, contra 1,4 s de `set_heights()`.
- **También en `GrassGround`:**
  - `ray_hit()`: dónde un rayo encuentra el suelo (los pinceles apuntan con él);
  - `resize_area()`, `layout()` / `set_layout()`;
  - `map_empty_in()`;
  - la señal `map_painted`.
- **El plugin** agrega los globales de shader que falten cada vez que arranca el editor, así una actualización trae los suyos.
- **Ejemplo:** un sendero de tierra pintado con pasto corto a los lados, manchas de flores, una mancha seca, y pasto pisado que se vuelve a levantar; su suelo muestra tierra en el sendero.
- **Tests:** 51, y un chequeo del editor de 41 que pinta, deshace, guarda, arrastra asas y arma un campo nuevo.

## 0.1.0

- **GrassField3D**: pasto alrededor de la cámara en la GPU, en celdas cuadradas que se mueven con ella.
  - Por tipo de hoja, un MultiMesh compartido por tier, cada tier un prefijo de las mismas hojas repartidas parejo, así nada aparece de golpe.
  - Los límites de cada celda se ajustan a su suelo, así el renderer la descarta.
  - Centrado donde mira la cámara (nunca más adelante de lo alta que está), o en un nodo `center`.
  - `enabled` libera todas las celdas. No se dibuja nada headless ni en un servidor dedicado.
  - En el editor sigue a la cámara de la vista 3D dentro de `editor_radius`.
  - `stats`: celdas, hojas, draws, en total, a la vista y por tipo.
- **GrassGround**: el suelo sobre `area`, en una textura float (altura, normal, suelo).
  - Horneado desde los colliders (alturas exactas) o escrito desde los datos del juego (`set_heights`).
  - `slope_fade` raleа y acorta el pasto en suelo empinado.
  - `density_texture` y `size_texture` pintadas, y la `color_texture` del suelo.
  - `area_changed` para una parte que cambió en el juego, con la textura subida una vez por frame.
  - `bake_cost()`, y un aviso en el inspector para un horneado grande.
- **GrassLook**: un `.tres` por look (un bioma, una estación, una paleta), todo uniforms, así cambiar de look no reconstruye nada.
  - Forma: alturas de 0,25 a 0,8 m, ancho, inclinación, `align_to_normal`, matas.
  - Color: base, punta, variación, el tinte del suelo, y un color que comparten el pasto lejano y el suelo.
  - Luz: translucidez, sombra en la raíz, redondez, engrosado según la vista.
  - Viento: respuesta, aleteo, luz de las ráfagas.
- **GrassMesh**: tipos de hoja mezclados por peso (la hoja del kit o cualquier malla), cada uno un prefijo de su parte.
  - Tamaño, una máscara de dónde crece.
  - Texturas albedo, normal y ORM, alpha scissor con sombras recortadas, tinte, cuánto se aplica la paleta, y doblado desde el color de vértice.
- **GrassWind**: el viento del mundo, compartido con uniforms globales de shader.
  - Bandas de ruido sin costuras viajan a su velocidad, y las ráfagas las coronan.
  - Los cambios entran mezclándose en `blend_time` y el patrón nunca salta.
  - `time_override` lo congela; se detiene con la pausa.
  - `grass_wind.gdshaderinc` para cualquier shader; `grass_ground.gdshaderinc` deja que el suelo del juego se encuentre con el color del pasto lejano y lleve las bandas de las ráfagas.
- **GrassQuality**: densidad, radio, densidad cercana y lejana, celdas, tiers (8), segmentos (a la mitad en cada paso hacia afuera, mezclados antes de un cambio), `min_blade_pixels`, `near_fade`, sombras; `preset()`, `blades_in_ring()`, `describe()`.
- **Claros** por grupo (`GrassClearing`) y a mano (`GrassClear3D`, con su gizmo); **pisoteo** por grupo, cada cuerpo con su propio ancho.
- **El shader de la hoja**:
  - Salidas tempranas, la más barata primero, con una sola lectura del suelo.
  - Una hoja Bézier cúbica a lo largo de la normal del suelo, el empuje y el aleteo del viento, el pisoteo.
  - Filas del LOD mezcladas con la forma más gruesa, engrosado en espacio de vista, normales redondeadas que tienden a la del suelo.
  - Ancho nunca menor a `min_blade_pixels`; más bajas cerca del lente y en el borde del anillo.
  - Nada de `instance uniform`. Forward+ y Compatibility.
- **Plugin**: gizmos, y los globales de shader de GrassKit agregados a Project Settings (solo los que faltan).
- **Ejemplo** `grass_3d`: tres looks (uno con flores), una tormenta, un cráter, pisoteo, claros, un shader de suelo que se encuentra con el pasto. **Tests**: `grasskit_lab` (31), y un chequeo del editor (`GRASSKIT_EDITOR_CHECK=1`).
