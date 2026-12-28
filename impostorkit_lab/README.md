# impostorkit_lab

- **Qué es:** un proyecto Godot chico, en Forward+, que corre el ejemplo y los tests de ImpostorKit sin ningún juego.
- **Qué no es:** un juego. `addons/impostor_kit` es un symlink a la copia canónica del kit.
- **Quién habla con quién:** nadie más. Los tests arman sus propios modelos.
- **Verificar:** `godot --resolution 64x64 --path impostorkit_lab --script res://addons/impostor_kit/tests/impostor_test_runner.gd` → `IMPOSTORKIT TESTS PASS (n)`. La primera vez, importá una vez antes (`godot --headless --path impostorkit_lab --import`). Con `--headless` también da PASS, pero los tests que miran lo que se dibuja no comprueban nada.
- **Jugar:** abrí el proyecto. F5 corre `minimal`: un árbol y una casa al lado de sus fotos, y 4000 atrás. Las fotos se sacan al empezar.
