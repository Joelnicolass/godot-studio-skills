---
name: godot-testing
description: >-
  Testea proyectos Godot 4 con GUT (GDScript) o GdUnit4 (C#) y los corre en CI
  (GitHub Actions: gdformat, gdlint, import headless y GUT). Usar al escribir
  tests unitarios, de escena, de Resources, señales, reglas puras o núcleo
  RefCounted, al armar el CI headless o al elegir un runner de tests de Godot.
  También para fugas de memoria (contar objetos, weakref), una escena que mide
  sin ventana, y leer el log y la memoria en un teléfono (iOS, Android).
---

# Godot — tests y CI

No inventes un runner. Detectá el que ya está (GUT, GdUnit4, script del repo). Si no hay y el usuario pidió tests: **GUT** para GDScript, **GdUnit4** si el proyecto es C#. No instales un framework sin decirlo.

Arquitectura: [godot-layered-architecture](../godot-layered-architecture/SKILL.md). Composición: [godot-composition-first](../godot-composition-first/SKILL.md). Lint y avisos de tipos: [godot-code-quality](../godot-code-quality/SKILL.md).

## Qué testear

| Capa | Cómo |
|------|------|
| Reglas puras (`class_name` + `static func`) y el núcleo puro de un nodo (`RefCounted`, al lado del nodo) | `MyRule.new()` o la llamada estática. Sin escena ni autoloads. Es el primer lote |
| Resource de tipo | Construir el Resource o cargar el `.tres`; no mutar el asset compartido |
| Nodo / componente | Agregarlo como hijo del test con `add_child_autofree`. Probar señales |
| Lo que corre en bucle (las decisiones de un bot, un ciclo de día, avisos que van y vienen) | Contar los objetos antes y después de N vueltas, y un `weakref` de lo que tiene que liberarse ([abajo](#lo-que-corre-en-bucle-no-crece)) |
| Feel / cámara / juicy | Playtest anotado. Un unit test verde no prueba que se sienta bien |

No tests de relleno. Cada test debe **fallar** si un criterio de aceptación se rompe.

## GUT (GDScript)

- **Instalar:** «GUT - Godot Unit Testing» desde la Asset Library, o un release de [bitwes/Gut](https://github.com/bitwes/Gut/releases). GUT 9.x es para Godot 4; elegí el release cuyas notas declaran tu versión de Godot. Habilitá el plugin.
- **Carpetas:** `res://test/unit/` (rápidos, reglas puras) y `res://test/integration/` (escenas). Archivos `test_*.gd`, `extends GutTest`, funciones `test_*`.
- `before_each` / `after_each` por test; `before_all` / `after_all` por script.
- Nodos: `add_child_autofree(scene.instantiate())`; `assert_no_new_orphans()` si sospechás fugas.
- Señales: `watch_signals(node)` y `assert_signal_emitted(node, "died")`.
- Input: helpers de GUT (`GutInputSender`), y **limpiarlos** en el teardown.
- `test/` y `addons/gut/` quedan fuera del export (filtro de exclusión del preset).
- Opciones por defecto en `res://.gutconfig.json`; las de la línea de comandos las pisan.

```bash
# From the project root (where project.godot is)
godot --headless --path "$PWD" --import      # clean checkout: builds the class_name cache
godot --headless --path "$PWD" -s addons/gut/gut_cmdln.gd \
  -gdir=res://test/unit -ginclude_subdirs -gexit
```

Devuelve `0` si todo pasa y `1` si algo falla: el CI usa ese código. `-gjunit_xml_file=<ruta>` escribe un informe JUnit. Pegá la salida real.

## Lo que corre en bucle no crece

Una fuga no rompe ningún test de reglas: crece de a poco hasta que el teléfono cierra el juego. Todo lo que corre una y otra vez lleva un test que cuenta:

```gdscript
func test_thirty_decisions_leave_nothing_behind() -> void:
	var bot := TurnBot.new(rules)
	for i in 5:
		bot.decide()  # warm-up: caches and first allocations
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 30:
		bot.decide()
	var grown := Performance.get_monitor(Performance.OBJECT_COUNT) - before
	assert_lt(grown, 300.0, "30 decisions keep at most a few objects (%d)" % grown)


func test_a_finished_match_is_freed() -> void:
	var rules := MatchRules.new()
	var ref: WeakRef = weakref(rules)
	rules.play_to_end()
	rules = null
	assert_null(ref.get_ref(), "nothing keeps a finished match alive")
```

- `OBJECT_COUNT` cuenta todo el proceso: el tope es holgado (no cero) y las vueltas de calentamiento van antes de medir.
- Un ciclo de `RefCounted` no aparece en `assert_no_new_orphans()`, que cuenta nodos: hace falta el conteo o el `weakref`. Cómo romper el ciclo: [godot-code-quality](../godot-code-quality/SKILL.md) §4.
- Para una partida entera, una escena en `debug/` que juega sola e imprime cada N frames los objetos, la memoria y el tiempo de frame, corrida sin ventana:

  ```gdscript
  extends Node
  ## Prints objects, memory and frame time every `every_frames` frames.
  ## What runs in a loop must stay flat.

  @export_range(1, 6000, 1, "suffix:frames") var every_frames := 120

  var _frames := 0


  func _process(_delta: float) -> void:
  	_frames += 1
  	if _frames % every_frames != 0:
  		return
  	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
  	var memory_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
  	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
  	print("soak frame=%d objects=%d mem_mb=%.1f ms=%.2f" % [_frames, objects, memory_mb, frame_ms])
  ```

  ```bash
  godot --headless --path "$PWD" res://debug/soak.tscn --quit-after 3600
  ```

  Después de los primeros segundos, los objetos y la memoria quedan planos. `MEMORY_STATIC` solo existe en un build de debug, y sin ventana el tiempo de frame es el de los scripts, no el de la GPU.

## En el teléfono

Un juego móvil se mide en el teléfono: la PC no muestra ni la memoria ni el calor del aparato.

- **El log.** `debug/file_logging/enable_file_logging` viene apagado fuera de la PC: prendelo en los builds de prueba (con un override `.mobile`). El log queda en `user://logs/godot.log` (`debug/file_logging/log_path`).
  - iOS: `user://` es la carpeta `Documents` de la app.

    ```bash
    xcrun devicectl device copy from --device <udid> --domain-type appDataContainer \
      --domain-identifier <bundle-id> --source Documents/logs --destination ./phone_logs
    ```

  - Android: `adb logcat -s godot` mientras corre.
- **iOS lo cierra sin crash log** (signal 9; con Xcode conectado, `EXC_RESOURCE RESOURCE_TYPE_MEMORY`): casi siempre es memoria (jetsam), no una excepción. No busques un error: mirá el medidor de memoria de Xcode (Debug navigator) mientras jugás. Sin Xcode, el aviso queda como `JetsamEvent` en Ajustes › Privacidad y seguridad › Análisis y mejoras › Datos de análisis. Si la memoria sube y no baja es una fuga: buscala con el conteo de arriba.
- Los mismos números de la escena de `debug/` (objetos, memoria, ms por frame) en el log del teléfono dicen si ahí también crece.
- **Un tirón solo la primera vez que aparece algo** (un efecto, una bala, un enemigo), peor en la web: es su shader que se compila, no una fuga. WarmupKit (`godot-warmup-kit`) lo dibuja una vez detrás de una pantalla de carga; su lab mide el frame más largo sin precalentar y precalentado (`warmupkit_lab/run/stutter.sh`).

## GdUnit4 (C#)

- Usá el runner de GdUnit4 del proyecto: scene runner y `simulate_action_*` según su API.
- No mezcles GUT y GdUnit4 en el mismo título sin motivo.

## CI (GitHub Actions)

Un workflow que hace en cada push y PR lo mismo que corrés a mano: formato, lint, import y tests. Fijá la versión exacta de Godot del proyecto.

```yaml
# .github/workflows/godot-checks.yml
name: Godot checks
on: [push, pull_request]

jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"
      - run: pip install "gdtoolkit==4.*"
      - run: gdformat --check scenes test
      - run: gdlint scenes test
      - uses: chickensoft-games/setup-godot@v2
        with:
          version: 4.x.y          # the project's exact version
          use-dotnet: false
          include-templates: false
      - run: godot --headless --path "$PWD" --import
      - run: godot --headless --path "$PWD" -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -ginclude_subdirs -gexit
```

- Ajustá las carpetas a las del proyecto, y `working-directory` si el juego vive en una subcarpeta.
- En un proyecto viejo con muchos hallazgos de lint, el código existente puede ir con `continue-on-error: true` hasta la pasada de `gdformat`. Los tests y el código nuevo bloquean desde el primer día.
- `npm test` o el typecheck de TS no aplican.

## Anti-patrones

- Instalar GUT «por las dudas» en un juego en el que el usuario no quería tests.
- Testear el `.tscn` entero para una suma que vive en una regla pura.
- Dejar nodos sin liberar.
- Algo que corre en bucle (un bot, un ciclo de día) sin un test de que no crece.
- Afirmar cobertura de feel con un `assert_eq` sobre un float de shader.
- Un CI que corre algo distinto de lo que corrés a mano.
