# groundkit_lab

- **Qué es:** un proyecto Godot chico, en Forward+, que corre el ejemplo y los tests de GroundKit sin ningún juego.
- **Qué no es:** un juego. `addons/ground_kit` es un symlink a la copia canónica del kit.
- **Quién habla con quién:** nadie más. Los tests ponen sus propios suelos y caminantes en el árbol.
- **Verificar:** `godot --headless --path groundkit_lab --script res://addons/ground_kit/tests/ground_test_runner.gd` → `GROUNDKIT TESTS PASS (n)`. La primera vez, importá una vez antes (`godot --headless --path groundkit_lab --import`). Algunos tests miran lo que se dibuja (que la marca aparezca, que el frente de la huella vaya hacia adelante, que un charco refleje una pared): comprueban algo solo sin `--headless`, con una ventana.
- **Chequeo del editor:** `godot --headless --editor --path groundkit_lab -- --groundkit-editor-check` → `GROUNDKIT EDITOR CHECK PASS (n)`. El plugin `editor_check` solo actúa con ese argumento. Abre una copia del ejemplo, cambia las capas y el detalle como el inspector, deshace, guarda, y mira que lo que arma el nodo no quede en la escena.
- **Captura:** `godot --path groundkit_lab --resolution 1280x720 --script res://probe/shot.gd -- <carpeta> 9` guarda el ejemplo a los 9 segundos. Con `from=x,y,z to=x,y,z` mira desde otro lugar.
- **La ola:** `godot --path groundkit_lab --script res://checks/wave_check.gd` (y con `--rendering-method mobile`) → `GROUND WAVE CHECK PASS`. Necesita una ventana. El suelo sube lo que dice la ola donde está la cresta, aunque el nodo esté corrido y girado; una cresta alta y cercana, vista desde abajo, no tiene agujeros; al terminar, el cuadro es el de antes.
- **La lluvia:** `godot --path groundkit_lab --script res://checks/rain_check.gd` (y con `--rendering-method mobile`) → `GROUND RAIN CHECK PASS`. Necesita una ventana. El agua cambia más cuanto más llueve, también en lo que refleja; el suelo seco y lo lejano quedan como estaban; al parar, el cuadro es el de antes. Con una carpeta después de `--`, guarda las imágenes.
- **Jugar:** abrí el proyecto. F5 corre `surfaces`: barro, arena y nieve, con dos que caminan. Un clic deja una marca redonda.
