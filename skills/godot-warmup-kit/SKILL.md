---
name: godot-warmup-kit
description: >-
  Una pantalla de carga que precalienta shaders y assets en un juego Godot 4,
  con el addon WarmupKit: un nodo Warmup dibuja una vez, detrás de la pantalla
  y frente a la cámara, lo que el nivel muestra después (efectos, partículas,
  balas, enemigos, cinemáticas, materiales que tu código cambia), como copias
  que no corren nada del código del juego, así la primera vez que aparece no
  hay tirón mientras se compila su shader. Peor en la web y con el renderer
  Compatibility. Encuentra qué precalentar en los exports del juego (scan),
  avisa cuánto lleva, y una WarmupScreen tapa un cambio de escena y carga el
  nivel en un hilo. Usar cuando el usuario cuenta un tirón, trabón, congelada
  o caída de frames la primera vez que aparece algo, stutter por compilación
  de shaders, una pantalla de carga, precargar o precompilar shaders,
  precalentar materiales o partículas, un primer frame lento en la web, o
  /add-warmup. No es la carga de partidas guardadas, los menús, la red ni lo
  que pasa cuando arranca el nivel.
---

# Godot — precalentar shaders detrás de una pantalla de carga (WarmupKit)

Addon `addons/warmup_kit/` en el proyecto del **juego**. Referencia: `addons/warmup_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project warmup_kit
```

Habilitá el plugin **WarmupKit** (`Warmup` y `WarmupScreen` en Crear nodo). Pedido acotado: `/add-warmup`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Primero medir, después precalentar.** El tirón pasa solo la primera vez que algo se dibuja: un efecto, una bala, un enemigo, una cinemática, un material que pone el código. Confirmá que es eso (la segunda vez no pasa) antes de sumar el kit. Pocos FPS todo el tiempo es otro problema.
- **Un Warmup en el nivel, no en el menú.** Qué variantes de shader se compilan depende de las luces, las sombras, la niebla y el environment que los rodean: precalentá en el nivel de verdad, debajo de una pantalla.
- **Primero `scan`, después las listas.** `scan` (prendido) encuentra los `PackedScene`, `Material` y `Environment` de los exports de tus scripts, de tus propios tipos de recurso (un `EnemyType` con su escena) y de las escenas que nombran, más los nodos que arrancan ocultos. Saltea los nodos del propio kit y una escena con su propio Warmup (otro nivel). En `scenes` / `materials` / `environments` va solo lo que no puede ver: una escena que tu código carga por ruta, un material que tu código arma, los entornos que crea un ciclo de día. El botón **List what it warms** del inspector imprime lo que encontró.
- **También los entornos.** Un ciclo de día o una cueva que cambia el `Environment` compila su cielo la primera vez: poné esos entornos en exports (scan los encuentra) o en `environments`; cada uno va a la cámara un momento y después vuelve el de la cámara.
- **Controla que compiló.** Un driver puede saltearse el frame que sigue a una compilación larga, así que una tanda puede no dibujarse nunca: el Warmup vuelve a recorrer la lista mientras una pasada tuvo un frame lento (`max_passes`, 3). Dejalo así; 1 solo para un juego que mide el costo.
- **Sin cámara todavía, igual anda.** Si la cámara del jugador aparece después, el Warmup usa una propia mientras precalienta.
- **El nivel espera a `finished`.** La partida, el reloj, la IA y los spawns arrancan ahí. `progressed(ratio)` alimenta una barra tuya.
- **Una pantalla encima.** `screen` = `warmup_screen.tscn` o una escena heredada con tu look (**Nueva escena heredada**). Sin pantalla, las copias se ven unos frames.
- **Desde un menú: `WarmupScreen.change_scene(get_tree(), ruta)`.** Primero se dibuja, carga el nivel en un hilo (en la web sin hilos, en el acto), cambia la escena y se le pasa al Warmup del nivel: una sola pantalla del menú al juego, media barra para los archivos y media para el precalentado. El nivel se nombra por ruta, así el menú no lo carga. Con `failed(path)`, devolvele el botón al jugador.
- **En una copia no corre nada del juego.** El kit arma cada escena con lo que guardó y copia solo las clases que dibujan: sin script, física, sonido, video, timer, cámara ni animation player. Lo que el juego pone por código en `_ready` (un material, una malla) no está en la copia: guardalo en la escena o listá el material.
- **Ningún kit depende de otro.** Con MpKit, el mundo conecta el Warmup al MpFlow (abajo); el kit no tiene red.

## Con MpKit

`MpFlow.world_reports_loaded` prendido, y en el mundo:

```gdscript
func _ready() -> void:
	var flow := MpFlow.find_in_tree(self)
	if flow != null:
		%Warmup.progressed.connect(flow.report_world_progress)
		%Warmup.finished.connect(flow.report_world_loaded)
```

Cada peer cuenta como cargado en la puerta de arranque cuando su mundo está precalentado; la puerta pausa el árbol y el Warmup sigue igual. Un servidor dedicado no tiene pantalla: su Warmup termina en el acto. Si la pantalla de carga del juego ya escucha `world_load_progressed`, dejá `screen` vacío.

## Árbol

```
Menu (Control, menu.gd)              # Play → WarmupScreen.change_scene(get_tree(), "res://levels/forest/forest.tscn")

Forest (Node3D, forest.gd)           # arranca la partida con %Warmup.finished
├── WorldEnvironment, Sun, Camera3D
├── Spawner (Node3D, spawner.gd)     # @export var bullet: PackedScene → lo encuentra scan
└── Warmup (Warmup)                  # scan prendido; screen = warmup_screen.tscn (o la tuya, heredada)
```

Arrancá desde `addons/warmup_kit/examples/minimal/menu.tscn` (menú → nivel con una ráfaga; Espacio la dispara).

## Qué va dónde

| Kit | Juego |
|---|---|
| Encontrar lo que se muestra después (`scan`), copiarlo sin código, dibujarlo una vez frente a la cámara | Qué escenas y materiales existen, qué hace cada uno |
| `progressed`, `finished` | Cuándo arranca la partida, qué queda en pausa mientras tanto |
| `WarmupScreen`: una barra, un texto, un fundido, el cambio de escena en un hilo | El look de la pantalla (una escena heredada), sus textos (claves de traducción) |
| Nada en un servidor sin pantalla | Si el servidor espera a sus clientes (la puerta de MpKit) |

## Listo cuando

- El `Warmup` no muestra avisos, y **List what it warms** lista cada efecto, bala, enemigo y material que trababa.
- Jugando desde el menú: la pantalla tapa todo el cambio, la barra se llena, y la primera aparición de cada efecto no traba (medilo en el destino más lento: el build web, un teléfono).
- En la web: el build se exporta sin hilos y se prueba en el navegador.
- `godot --headless --path warmupkit_lab --script res://addons/warmup_kit/tests/warmup_test_runner.gd` da `WARMUPKIT TESTS PASS` (en el repo del kit); `warmupkit_lab/run/stutter.sh` mide el tirón con ventana.

## Antipatrones

- Un Warmup en una escena vacía o en el menú: las variantes dependen de las luces y el environment del nivel.
- Cargar el nivel desde el menú con un export `PackedScene` o un `preload`: carga con el menú, antes de que se vea la pantalla. Nombralo por ruta.
- Una escena que se carga armando la ruta (`"res://fx/" + name + ".tscn"`): `scan` no la ve; exportala o listala.
- Arrancar la partida en el `_ready` del nivel: esperá a `finished`.
- Instanciar los efectos de verdad fuera de pantalla para precalentarlos: corren sus scripts (sonidos, spawns, puntaje). Las copias del kit no tienen código.
- Una segunda pantalla de carga encima de la del kit: una sola pantalla; `show_progress` deja que tu propia carga la maneje.
- Precalentar en cada frame o en `_process`: corre una vez por nivel, detrás de la pantalla.
