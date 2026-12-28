# graphkit_lab

- **Qué es:** un proyecto Godot chico que corre el ejemplo y los tests de GraphKit sin ningún juego.
- **Qué no es:** un juego. `addons/graph_kit` es un symlink a la copia canónica del kit.
- **Quién habla con quién:** nadie más. Los tests arman sus propios grafos (un diálogo, un árbol, rutas con peaje, calles de una mano) y `test_nodes` pone los nodos en el árbol.
- **Verificar:** `godot --headless --path graphkit_lab --script res://addons/graph_kit/tests/graph_test_runner.gd` → `GRAPHKIT TESTS PASS (n)`. La primera vez, importá una vez antes (`godot --headless --path graphkit_lab --import`).
- **Chequeo del editor:** `godot --headless --editor --path graphkit_lab -- --graphkit-editor-check` → `GRAPHKIT EDITOR CHECK PASS (n)`. El plugin `editor_check` solo actúa con ese argumento. Abre una copia del ejemplo, cambia la semilla y la cantidad de puntos como el inspector, deshace, guarda, y mira que las copias que arma el nodo no queden en la escena.
- **Jugar:** abrí el proyecto. F5 corre `minimal`: **New** arma otro grafo y **Change** cierra una conexión y abre otra.
