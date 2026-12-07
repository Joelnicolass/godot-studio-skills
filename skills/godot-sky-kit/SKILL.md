---
name: godot-sky-kit
description: >-
  Cielos de cualquier tipo para un juego Godot 4 3D, con el addon SkyKit: un
  SkyComposer apila capas en un solo shader de cielo (un degradado, una
  atmósfera física, una panorámica, el espacio, el sol, la luna con fases,
  estrellas, auroras, planetas, nubes 2D en estilo realista, toon, pintado o
  pixel, nubes volumétricas, colinas, bruma, rayos de sol, relámpagos), con 14
  recetas listas; un SkyDayCycle mueve el sol y la luna a lo largo del día con
  una paleta y pone la luz, la niebla y la exposición según la hora; SkyWeather
  trae tormentas y relámpagos iguales en todas las máquinas; SkyCloudShadows
  proyecta las sombras de las nubes en el suelo; SkyCloudPuffs3D dibuja nubes de
  malla; SkyCloudPass dibuja nubes volumétricas delante del mundo para volar a
  través de ellas; SkyCloudBuffer las marcha de a poco en cada frame (sin grano,
  muchos menos rayos). Compatibility (WebGL 2), Forward+ y Mobile, se ve en el
  editor. Usar cuando el usuario quiere un cielo, un skybox, un ciclo de día y
  noche, el amanecer y el atardecer, una luna, estrellas, una aurora, un cielo
  espacial, nubes, nubes volumétricas, volar entre las nubes, sombras de nubes,
  rayos de sol (god rays) en el cielo, clima, una tormenta, relámpagos, un cielo
  toon, pintado o pixel, o /add-sky. No es lo que decide el reloj del juego (qué
  pasa de noche), ni las partículas de lluvia o nieve, ni el postproceso sobre
  el mundo.
---

# Godot — cielos de cualquier tipo (SkyKit)

Addon `addons/sky_kit/` en el proyecto del **juego**. Referencia: `addons/sky_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project sky_kit
```

Habilitá el plugin **SkyKit** (agrega los uniforms globales de shader del kit a Project Settings). Pedido acotado: `/add-sky`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Arrancá desde una receta.** `recipes/` tiene clear_day, cumulus, cirrus_and_cumulus, overcast, sunbeams, storm, volumetric_day, volumetric_sunset, cumulonimbus, toon, painted, pixel, space y aurora_night. Elegí la más parecida en el showcase (`examples/showcase/showcase.tscn`, F6; su panel elige la receta), duplicala en el juego (`sky/forest_sky.tres`: **Duplicate...** en el dock FileSystem, o desde un script `ResourceSaver.save(load(kit_recipe).duplicate(true), game_path)`; el texto de un archivo copiado conserva el `uid="…"` del kit: sacalo) o hacela propia de la escena (**Make Unique (Recursive)** en el inspector) y cambiá la copia en el inspector mientras la vista 3D la muestra. Nunca edites la receta ni la paleta del kit: el editor guarda el cambio en el archivo del kit, y el composer y el ciclo del día avisan si se usa una tal cual.
- **Un composer por cielo, un ciclo del día por mundo.** El composer dibuja el cielo del `WorldEnvironment`; el ciclo del día es el dueño de las `DirectionalLight3D` del sol y la luna (su rotación, color, energía, visibilidad) y escribe la luz ambiente, la niebla y la exposición del Environment. Nada más en el juego gira el sol ni escribe eso.
- **El reloj del juego es del juego.** La `hour` del ciclo del día es una vista de él: un juego con su propio reloj (turnos, un calendario) pone `hour` desde él con `running` apagado; un juego multijugador llama a `sync(seconds_since_start)` en cada máquina. Lo que pasa de noche (spawns, tiendas que cierran) escucha `sunrise` / `sunset` o lee `is_day()`.
- **Preguntá primero el renderer y los destinos.** Las nubes volumétricas (`SkyVolumetric`) se dibujan en todos los renderers, la web incluida (Compatibility las marcha a resolución completa con `compatibility_steps`; con un `SkyCloudBuffer`, un dieciseisavo en cada frame). Para un teléfono débil: `on_compatibility = FALLBACK` (nubes 2D con los mismos números) o nubes 2D, un `SkyAtmosphere.steps` más bajo, nubes de malla con `detail = 1`.
- **Las nubes delante del mundo son nodos, no capas.** Cada capa se dibuja en el cielo, detrás de todo. Para volar dentro de las nubes o ver una montaña meterse en ellas: `SkyCloudPass` (volumétricas; todos los renderers, no sobre nubes con `on_compatibility = FALLBACK`) o `SkyCloudPuffs3D` (mallas, en todos lados).
- **Nubes volumétricas con un `SkyCloudBuffer`.** Marcha un dieciseisavo de los rayos de la vista en cada frame y los guarda; el cielo y el pase lo leen. Agregá uno con cualquier manto volumétrico, salvo que el juego tenga dos cámaras que vean las nubes (sigue a una). Para apagarlo, sacalo del árbol.
- **Las sombras siguen a un manto.** La primera capa de nubes con `casts_shadows` define dónde están las nubes; `SkyCloudShadows`, los rayos de sol y las nubes de malla lo leen. Un segundo manto (cirros) apaga `casts_shadows`.
- **El clima son datos.** `SkyWeather.change_to(cover, storm, seconds)` desde los eventos de clima del juego; los relámpagos son los mismos en cada máquina a partir de `rng_seed` (o el `rng` de la partida) y `sync()`. El trueno es un sonido del juego, que suena desde `struck` después de `thunder_in`.
- **La cobertura del clima mueve la de cada manto.** En 0.5 cada capa de nubes queda como la dejó la receta, 0 despeja el cielo, 1 lo cubre. Un manto que conserva su cobertura sea cual sea el clima (un cirro alto) pone `cover_from = OWN`.
- **Un cielo cubierto apaga la luz.** Dale el `SkyWeather` al `SkyDayCycle` (`weather`): pasada una cobertura de 0.5 el sol y la luna se apagan y se vuelven grises (`overcast_light`, `overcast_color`; la luna solo con el `moon_color` de la paleta), las sombras se debilitan, y una tormenta espesa la niebla (`storm_fog`; no la volumétrica), mientras el cielo conserva el sol despejado. El ciclo fuera del árbol les devuelve a sus luces la luz despejada. Con `SkyCloudShadows` prendido, bajá su `darkness` con el cielo cerrado.
- **El cielo nunca está quieto.** El `wind` del composer lleva las nubes y su `cloud_evolution` les cambia la forma (1: una nube se vuelve otra en unos dos minutos; 0: solo las mueve el viento); `time_scale` corre todo el movimiento propio del cielo más rápido o más lento. Un juego multijugador llama al `sync(seconds)` del composer junto con el del ciclo del día y el del clima, así todos los jugadores ven las mismas nubes.
- **Una luz de destello necesita Sky Mode Light Only**, o el cielo la toma por el sol.
- **Precalentalo.** El shader del cielo se compila la primera vez que dibuja: en la web eso es un tirón. Cargá el nivel detrás de una pantalla de carga que precaliente shaders (WarmupKit: `/add-warmup`).
- **Una capa propia** extiende `SkyLayer` (los hooks, en el README) cuando ninguna capa ni receta lo hace; **Bake to files** cuando un equipo quiere un `.gdshader` común para editar.
- **Ningún kit depende de otro.** El juego los conecta (su clima a `change_to`, su reloj a `hour`).

## Árbol

```
Level (Node3D)
├── WorldEnvironment                 # su Environment no necesita cielo: lo pone el composer
├── Sun (DirectionalLight3D)         # su dueño es el ciclo del día
├── Moon (DirectionalLight3D)        # su dueño es el ciclo del día
├── Flash (DirectionalLight3D)       # Sky Mode: Light Only; la flash_light del clima
├── SkyComposer                      # recipe = sky/forest_sky.tres
├── SkyDayCycle                      # palette vacía (su propia copia de earth) o la del juego; moon = Moon
├── SkyWeather                       # rng_seed o el rng de la partida
├── SkyCloudShadows
└── Weather (Node, weather.gd)       # del juego: tormentas → %SkyWeather.change_to(); struck → trueno
```

Arrancá desde `addons/sky_kit/examples/minimal/minimal.tscn` (guardada en el juego, su receta y su paleta siguen siendo las del kit: hacé únicas las dos, como dicen los avisos); cada receta y cada pieza, prendidas y apagadas desde un panel, están en `examples/showcase/showcase.tscn`.

## Qué va dónde

| Kit | Juego |
|---|---|
| Las capas, las recetas, el shader | Su propia receta (una copia), su propia capa si hace falta |
| El camino del sol, las luces, la luz y la niebla del Environment según la hora | La hora (o su reloj), la latitud y la estación de su mundo, su paleta |
| Cobertura, tormenta, relámpagos, el destello | Cuándo llega una tormenta, el sonido del trueno, qué hace un rayo en el juego |
| Sombras, nubes de malla, el pase de nubes | Cuáles de ellos pueden pagar sus destinos |

## Listo cuando

- Ningún nodo de SkyKit muestra avisos; la vista 3D muestra el cielo, y mover la `hour` del ciclo del día muestra el amanecer, el mediodía y la noche como los verá el juego.
- El cielo se ve igual en el renderer con el que sale el juego (un build web si tiene uno), y mantiene el frame rate en el destino más lento.
- Los reflejos en las cosas brillantes siguen la hora sin un salto visible (`reflections_every`).
- `godot --headless --path skykit_lab --script res://addons/sky_kit/tests/sky_test_runner.gd` da `SKYKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Un script que gira el sol o pone los colores del Environment en cada frame al lado de un `SkyDayCycle`: dos dueños.
- `TIME` o un uniform cambiado en cada frame en un shader de cielo propio del juego: vuelve a renderizar los reflejos en cada frame. Leé `skykit_time` (un global) en su lugar.
- `SkyCloudPass` o `SkyCloudBuffer` sobre nubes con `on_compatibility = FALLBACK` en Compatibility: no tienen nada que marchar.
- Editar `recipes/*.tres` o `palettes/*.tres` del kit en vez de una copia.
- `cloud_evolution` y `wind` los dos en 0 para un cielo que debería sentirse vivo: las nubes parecen pintadas.
- Esperar de SkyKit partículas de lluvia, nieve o niebla: son del juego (GPUParticles3D), y leen `skykit_weather` si quieren.
