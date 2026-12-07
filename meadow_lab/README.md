# meadow_lab

- **Qué es:** una escena fotorrealista sin juego. Un reloj de pie está en una pradera rodeada por un bosque de abetos, con velas prendidas alrededor y lluvia. El día corre desde la tarde, una hora cada 10 segundos, así el sol se pone detrás de los árboles y quedan las velas. Junta los kits, más lo que trae Godot:
  - **GrassKit:** el pasto, con hojas de foto y matas escaneadas, mapas pintados de densidad, altura y manchas secas y altas, y un viento marcado en ondas. Cada hoja sale del suelo: su raíz lleva el color horneado del suelo y se funde en el suyo hacia arriba, y el suelo entre las hojas queda en su sombra. El mismo viento mueve los abetos, el polen, las hojas y hojas de pasto que vuelan frente a la lente, y las llamas y chispas de las velas. **Fit crown** ilumina la copa de cada abeto como un solo volumen.
  - **SkyKit:** nubes volumétricas, el día, lluvia y rayos, y las sombras de las nubes en el suelo.
  - **PostKit:** rayos de sol, destellos, una viñeta fuerte y un leve borde de color en los costados.
  - **Godot:** FSR 2, niebla volumétrica y la profundidad de campo de la cámara, que empieza unos metros detrás del reloj y crece despacio. La niebla cerca de la cámara es volumétrica y la ilumina el sol, así las sombras de los árboles se ven en ella como haces.
  - **Las velas** (`candles/`, propias del lab): candelabros de bronce con llamas, chispas y luz dibujadas por `CandleHolder`. Cada candelabro tiene una luz cálida que cae con el cuadrado de la distancia y tiembla con sus llamas, así sus sombras tiemblan también. Una respiración lenta, un temblor más rápido y de vez en cuando una caída laten juntos en la luz y en las llamas, y una corriente de aire por el claro baja todas las luces a la vez; todo más con viento. Los cinco candelabros grandes proyectan sombras del reloj y de los candelabros, tan suaves como abiertas están sus llamas, y nítidas de cada modelo sobre sí mismo (los brazos sobre el pie, una vela sobre la de al lado). La cera brilla un poco en la oscuridad.

  Los modelos y las texturas son escaneos de Poly Haven.
- **Qué no es:** un kit, un test ni un ejemplo para copiar entero. Le pidió una sola cosa a GrassKit 0.5.0: hojas que salen del suelo (`ground_reach`, `under_shade`, `grasskit_under_cover`). Los kits nunca se nombran entre sí: el lab los junta.
  - Necesita SkyKit (v0.62.0).
  - Solo Forward+, en una computadora. No está probado en la web ni en un teléfono.
- **Quién habla con quién:** solo `meadow.gd`.
  - Las agujas del reloj siguen `SkyDayCycle.hour`.
  - Las velas iluminan el suelo a medida que baja el sol: nada con el sol a 10° de altura, del todo cuando ya está bajo el horizonte. Sus llamas se inclinan con el viento de GrassKit.
  - La tecla de lluvia mueve juntos el clima (`SkyWeather.change_to`), el paso del viento y la lluvia.
  - Los abetos leen el viento de GrassKit en sus materiales (`GrassSway`), y el `SkyComposer` recibe la misma dirección para sus nubes.
  - La lluvia, las partículas del viento y las hojas de pasto que vuelan van con la cámara; la tecla del viento también pone cuántas vuelan.
  - El `PostStack` lee el sol que gira `SkyDayCycle`.
- **Jugar:** abrí el proyecto y apretá F5. La cámara mira el reloj de frente, a diez metros.
  - Arrastrá con cualquier botón del mouse para girar; la rueda la acerca.
  - 1 a 4: vistas (de frente, de cerca, de costado, desde arriba y más lejos).
  - Espacio: calma, brisa, ventarrón. R: prende y apaga la lluvia. F: un rayo.
  - T: la hora siguiente. Y: el día se detiene o vuelve a correr.
  - C: prende y apaga las copas de los abetos (apagadas, cada tarjeta se ilumina sola). H: oculta la ayuda.
  - La ayuda muestra los frames por segundo.
- **Probar ajustes:** abrí `tuning/tuning.tscn` y apretá F6. Un panel sobre la pradera prende y apaga sus partes mientras corre, con el tiempo de cada frame al lado:
  - V-Sync y la resolución de FSR 2.
  - El SSAO y el SSIL de Godot, y el AO de PostKit, cada uno con su calidad y su intensidad.
  - La bruma volumétrica contra la niebla común que reemplazó, los rayos de sol, la viñeta, el borde de color y las sombras de las nubes.
  - Formas de darle más peso al reloj: una vista más cerca con una lente más larga, un claro más ancho, una mancha de sol por un hueco entre las nubes, la rugosidad de la madera.
  - Lo que más cuesta: el pasto, sus segmentos y su alcance, el bosque, la sombra del sol y las sombras de las velas.

  Nada de lo que cambia se guarda. Tab lo oculta.
- **Mirarlo:** `godot --always-on-top --path meadow_lab --script res://probe/shot.gd -- <carpeta>`. Juega la escena con la cámara y el día quietos y guarda un frame por vista (`meadow_<hora>_<vista>.png`). Imprime `MEADOW SHOT <archivo>` con los frames por segundo (sin V-Sync) y los triángulos dibujados, y después `MEADOW SHOTS DONE`.
  - Opciones después de `<carpeta>`: `--views=13` elige vistas, `--hour=<h>` pone la hora, `--dry` para la lluvia, `--freeze` deja el viento quieto en un momento.
  - Dejá la ventana adelante: en una Mac, una ventana tapada por otras no se dibuja, y los números y las imágenes salen mal.
- **Lo que cuesta:** una Apple M4 con una ventana de 1600 × 900, FSR 2 a 1.0 (la resolución de la ventana, FSR 2 solo como antialiasing: sin TAA ni MSAA), con lluvia, sin V-Sync. A las 17:06, vista 1: 32 fps, vista 2: 33, vista 3: 27, vista 4: 24. La vista 1 de noche: 30. De dos millones y medio a cuatro millones de triángulos.
  - **Dónde se va,** apagando una parte por vez: el pasto, de 7 ms (vista 1, de noche) a 13 ms (vista 4, de día); la sombra del sol, unos 7 ms en la vista 4, casi todo el pasto leyendo la sombra; el bosque, de 2 a 5 ms; las sombras de las velas, unos 4 ms de noche; PostKit, cerca de 1 ms; la niebla volumétrica, casi nada.
  - **FSR 2 en una Mac:** Godot 4.7 trae `rendering/scaling_3d/mode.macos = 0` (bilineal), que le gana a `mode`, por eso `project.godot` también pone `mode.macos=2`. Sin eso el lab no tiene antialiasing. La sonda imprime con qué escalador corrió.
  - **El bosque:** 558 abetos, 200 de ellos en las laderas que rodean el valle, así el horizonte es una línea de árboles en la bruma. `MeadowTrees` dibuja cada modelo con MultiMeshes, uno por cuadrado de 16 m, así cada cuadrado se descarta por su cuenta. Godot hace los niveles de detalle al importar un modelo (`generate_lods`) y elige uno para todo un cuadrado desde su punto más cercano, así un cuadrado chico se ajusta a la distancia de cada árbol. A más de 60 m de la cámara, un cuadrado dibuja el `_far.glb` del modelo, con un tronco de unos cientos de triángulos y la mitad de las tarjetas. Más cerca, el árbol que se ve es el modelo entero y su sombra es la del `_far.glb`, dibujado solo para la sombra. Los cuadrados a más de 88 m del reloj no proyectan sombra.
  - **El sol:** dos cortes de sombra en un atlas de 2048 (con 4096 costaba unos 5 ms más), sombras suaves por el tamaño del sol (`light_angular_distance`, unos 2 ms).
  - **El pasto:** 40 hojas por metro cuadrado hasta 11 m, raleando hasta un quinto a los 40 m. La hoja propia del kit con una foto puesta es barata, y la mayor parte de la pradera está hecha con ella. Las matas escaneadas son una malla por hoja a cualquier distancia (unos 2 ms acá), por eso tienen pesos bajos. El pasto no proyecta sombra, ni del sol ni de las velas.
  - **Las velas:** solo los cinco candelabros grandes proyectan sombras, y solo del reloj y de los candelabros (capa de render 3): el suelo costaría de 12 a 15 ms más, y la sombra de una vela casi no se ve en él. Las velas sueltas no proyectan.
  - **El suelo:** cada uno de sus dos juegos de texturas se lee solo donde se ve.
  - **Sin claros en los troncos:** en su lugar, el pasto se raleó al pie de cada abeto en el mapa de densidad pintado. Cuarenta y ocho claros cuestan unos 12 ms acá.
  - **Sin SSAO:** el de Godot cuesta unos 6 ms acá aun en su calidad más baja, porque dibuja el pasto una vez más para sus normales. El pasto sombrea sus propias raíces. La escena de ajustes lo tiene, y también el SSIL, para comparar.
- **Armarlo de nuevo:**
  - **Escena:** `godot --headless --path meadow_lab -s res://tools/build_meadow.gd` escribe `meadow.tscn` desde código: la luz y el cielo, la cámara, el suelo, el pasto y sus mapas pintados, el reloj, las velas, el bosque desde una semilla y la máscara del suelo del bosque. También ajusta las copas de los abetos. Al correrlo se pierden los cambios hechos a la escena en el editor. Cuando cambia el bosque, importá y corrélo otra vez, porque el suelo lee la máscara nueva después de importar.
  - **El color de las raíces:** `godot --always-on-top --path meadow_lab -s res://tools/bake_ground_color.gd` lo hornea desde el suelo (el **Bake ground colour** de GrassKit, que también está en el menú GrassKit del editor). Corrélo después de la escena, y después de cambiar el suelo, el bosque o el `under_grass` o el `under_shade` del look. El armador de la escena conserva el último horneado. El suelo está en la capa de render 2 (`ground`), la única que ve el horneado.
  - **Modelos y texturas:** `tools/export_assets.py` (Blender 5.2, sin ventana) convierte las fuentes en archivos `.glb`, `.obj` y WebP. Su encabezado tiene una tabla de trabajos. También hace los abetos más livianos, de cerca y de lejos, les saca a los candelabros las llamas pintadas y marca dónde va cada llama, y recorta la cera del bronce para su brillo.
  - **Hojas de foto:** `tools/cut_blades.py` las recorta de `Blades of Grass.png`.
- **Assets:**
  - De [Poly Haven](https://polyhaven.com) (CC0): `vintage_grandfather_clock_01`, `fir_tree_01`, `fir_sapling_medium`, `grass_bermuda_01`, `grass_medium_01`, `brass_candleholders`. Las texturas del suelo son `leafy_grass` (la tierra de la pradera) y `forrest_ground_03` (el suelo del bosque).
  - Un paquete de pasto dado para el lab: `grass variations.fbx` con `Blades of Grass.png`.
