# Changelog de GrassKit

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
