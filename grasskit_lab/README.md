# grasskit_lab

- **Qué es**: un proyecto Godot chico que corre los ejemplos y los tests de GrassKit sin ningún juego.
- **Qué no es**: un juego. `addons/grass_kit` es un symlink a la copia del propio kit.
- **Con qué habla**: con nada más. Los tests arman sus propias escenas; `test_examples` juega los ejemplos (`minimal_3d`, `grass_3d`, `wind_3d`, `stains_3d`, `crown_3d`) con sus propias teclas y métodos.
- **Cómo se chequea**: `godot --headless --path grasskit_lab --script res://addons/grass_kit/tests/grass_test_runner.gd` da `GRASSKIT TESTS PASS (n)`.
  - Un solo archivo: `-- --only=test_field`.
  - Después de agregar un script con un `class_name` nuevo, importá una vez primero: `godot --headless --path grasskit_lab --import`.
- **Chequeo del editor**: `GRASSKIT_EDITOR_CHECK=1 godot --headless --editor --path grasskit_lab` maneja un editor real como lo hace una persona e imprime `EDITOR CHECK PASS`:
  - el pasto alrededor de la vista 3D, el aviso de suelo plano, Bake ground y su deshacer;
  - seleccionar el campo, pintar con el mouse (Ctrl borra), deshacer y rehacer, las teclas, guardar la escena;
  - el pincel Kind, Fill y Clear del menú;
  - las asas del área y de un claro;
  - un campo nuevo que se arma solo, un botón de preset de calidad;
  - **Fit crown** en el inspector de un árbol con un material de copa: ajusta, deshace, rehace, guarda; la copa se dibuja mientras está seleccionado;
  - un `.glb` importado con **Use External** hacia un material de copa e instanciado: **Fit crown** en su raíz ajusta las hojas de adentro y dibuja sus anillos en su color, por delante de las hojas; al deshacer, el inspector dice que no hay copa y los anillos se van; se guarda; un material de copa guardado adentro de una escena instanciada no se toca, y el inspector dice por qué;
  - un `.tres` de malla con su material de copa adentro se ajusta y se guarda en ese archivo; dos árboles seleccionados juntos tienen un solo **Fit crown**.

  Trabaja sobre una copia del ejemplo en `scratch/editor_check/` (los archivos del addon quedan como están). Lo hace el plugin propio del lab, `addons/grasskit_editor_check`; sin esa variable no hace nada.
  - `GRASSKIT_EDITOR_SHOTS=<carpeta> godot --editor --path grasskit_lab` (con ventana) guarda lo que muestra la vista 3D, y el editor entero con un pincel en la mano.
- **Horneado del color del suelo** (renderiza, así que necesita una ventana): `godot --path grasskit_lab --script res://checks/bake_color_check.gd` (y con `--rendering-method gl_compatibility`) imprime `BAKE COLOR CHECK PASS`; `BAKE_COLOR_PNG=<archivo>` guarda la imagen.
- **El color en cada renderer** (renderiza, así que necesita una ventana): `godot --path grasskit_lab --script res://checks/sway_color_check.gd` (y con `--rendering-method gl_compatibility` o `mobile`) imprime `SWAY COLOR CHECK PASS`. Pone `sway_leaves` (recoloreado) y `sway_solid` (con musgo) al lado de un StandardMaterial3D del color que deberían dar, con la misma luz, y los dos tienen que leerse igual; también dibuja las partículas de viento para que su shader compile. `SWAY_COLOR_PNG=<archivo>` guarda el cuadro. Con los shaders de 0.3.0 falla en Compatibility.
- **La copa** (renderiza, así que necesita una ventana): `godot --path grasskit_lab --script res://checks/crown_check.gd` (y con `--rendering-method gl_compatibility` o `mobile`) imprime `CROWN CHECK PASS`. Una tarjeta que muestra el frente y otra que muestra el dorso se iluminan igual, y también dos tarjetas inclinadas al revés en el borde de la copa; una hoja de adentro y una del borde se tiñen con `crown_inner` contra `crown_outer`; una tarjeta que se mueve después de leer la copa conserva la luz de donde reposa; la copa de tarjetas del ejemplo tiene el lado del sol claro y se ve menos moteada. `CROWN_PNG=<carpeta>` guarda los cuadros y `CROWN_SHOTS=<carpeta>` el ejemplo antes y después (`crown_before.png`, `crown_after.png`).
- **La copa por masas** (renderiza, así que necesita una ventana, que puede quedar tapada): `godot --path grasskit_lab --script res://checks/crown_bake_check.gd` (y con `--rendering-method gl_compatibility` o `mobile`) imprime `CROWN BAKE CHECK PASS`. Una tarjeta que muestra el frente y otra que muestra el dorso, con la normal de su masa, se iluminan igual con los dos shaders de hojas, del lado de la luz y del otro.
- **Las manchas** (renderiza, así que necesita una ventana): `godot --path grasskit_lab --script res://checks/stain_check.gd` (y con `--rendering-method gl_compatibility` o `mobile`) imprime `STAIN CHECK PASS`. Sobre suelo pelado una mancha da el mismo color que un StandardMaterial3D de ese color; en el pasto, el medio toma su color y afuera no cambia ningún píxel; una larga queda delante de donde cayó; con otros texels o el nodo en otro lugar, la mancha sigue donde estaba; `clear()` devuelve el cuadro de antes. `STAIN_PNG=<carpeta>` guarda los cuadros y el ejemplo con cada sustancia de `stains/` (`stains.png`).
- **Globales de shader**: `project.godot` declara los de GrassKit (como hace el plugin), así el shader del suelo del ejemplo compila desde el principio.
- **Cómo se juega**: abrí el proyecto. F5 corre `grass_3d`; `godot --rendering-method gl_compatibility --path grasskit_lab` lo corre en Compatibility.
