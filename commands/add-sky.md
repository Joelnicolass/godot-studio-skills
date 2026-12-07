---
description: "Cielos de cualquier tipo (addon SkyKit): un SkyComposer apila capas en un solo shader de cielo desde una receta (realista, volumétrica, toon, pintada, pixel, espacio, tormenta), un SkyDayCycle mueve el sol y la luna a lo largo del día, SkyWeather trae tormentas y relámpagos, y las nubes proyectan sombras en el suelo."
---

Agregá un **cielo** al **proyecto Godot del juego** con el addon SkyKit:
- un `SkyComposer` con una receta para el look del juego (una copia de una de las del kit, ajustada en el inspector);
- un `SkyDayCycle` si el juego tiene un día (el sol, la luna, la luz, la niebla y la exposición según la hora);
- el clima, las sombras de las nubes, nubes de malla o nubes volumétricas delante del mundo, si el juego los quiere.

Después la persona mueve la hora y vuela por ahí; el agente arma y explica.

**No** son las partículas de lluvia, nieve o niebla, ni el postproceso sobre el mundo (`/add-post`). **No** decide qué pasa de noche en el juego.

Cargar: `godot-sky-kit`, `godot-composition-first`.

Si falta `addons/sky_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT sky_kit
```

Habilitá **SkyKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Qué look: ¿realista, nubes volumétricas, toon, pintado, pixel, estilo PS1, espacio, una tormenta? Una referencia (una captura, un juego) ayuda; el showcase (`addons/sky_kit/examples/showcase/showcase.tscn`, su panel) muestra cada receta y prende y apaga cada pieza.
2. Qué renderer y qué destinos: ¿la web o un teléfono (Compatibility), una computadora (Forward+, Mobile)?
3. ¿El juego tiene un día? ¿Su propio reloj (turnos, un calendario), tiempo real, o una hora fija por nivel? ¿Multijugador (todos los jugadores a la misma hora)?
4. Clima: ¿cambia? ¿Tormentas, relámpagos, truenos?
5. Nubes: ¿solo en el cielo, sus sombras en el suelo, nubes de malla, o volar a través de ellas?

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin SkyKit (agrega sus globales de shader)
[+] sky/forest_sky.tres                            # copia de recipes/cumulus.tres, ajustada
[~] levels/forest/forest.tscn                      # SkyComposer, SkyDayCycle, Sun, Moon, SkyCloudShadows
[~] world/game_clock.gd                            # la hora del juego → %SkyDayCycle.hour
[~] world/weather.gd                               # tormentas → %SkyWeather.change_to(); struck → trueno
```

Arrancá desde `addons/sky_kit/examples/minimal/minimal.tscn` (guardada en el juego, su receta y su paleta siguen siendo las del kit: hacé únicas las dos, como dicen los avisos).

## 3. Implementar

Seguí [godot-sky-kit](../skills/godot-sky-kit/SKILL.md) y `addons/sky_kit/README.md`.

- Un `SkyComposer` con la copia del juego de la receta más parecida (nunca el archivo del kit: **Make Unique (Recursive)** en el inspector, o un archivo del juego con **Duplicate...** del dock FileSystem), ajustada en el inspector mientras la vista 3D la muestra; su `wind` lleva las nubes y su `cloud_evolution` les cambia la forma (0 en los dos solo si el cielo tiene que parecer pintado).
- Un `SkyDayCycle` con sus luces del sol y la luna y una paleta (vacía: su propia copia de `palettes/earth.tres`; o la copia del juego de `toon.tres` u otra); el reloj del juego pone `hour` con `running` apagado, o `running` con `day_length`; `sync()` en multijugador; `latitude` y `season` para el lugar del mundo.
- Un `SkyWeather` si el clima cambia: los eventos del juego llaman a `change_to()` (la cobertura en 0.5 deja cada manto como lo dejó la receta, 0 despeja el cielo, 1 lo cubre); `struck` hace sonar el trueno después de `thunder_in`; una `flash_light` con Sky Mode Light Only. Dáselo al `SkyDayCycle` (`weather`) para que un cielo cubierto apague el sol y una tormenta espese la niebla (`storm_fog`).
- Un `SkyCloudShadows` para las sombras de las nubes; `SkyCloudPuffs3D` para nubes de malla; `SkyCloudPass` para volar a través de nubes volumétricas (todos los renderers); un `SkyCloudBuffer` con nubes volumétricas, para no tener grano y marchar menos rayos.
- En la web: nubes volumétricas con un `SkyCloudBuffer`. En un teléfono débil: nubes 2D (`on_compatibility = FALLBACK` para un manto volumétrico), menos pasos de atmósfera, nubes de malla con `detail = 1`.
- Decile a la persona cómo revisarlo: seleccionar el SkyDayCycle y mover `hour`; seleccionar el SkyWeather y apretar **Strike**; jugar y volar.

## 4. Listo cuando

- Ningún nodo de SkyKit muestra avisos; la vista 3D muestra el cielo a cualquier hora.
- El amanecer, el mediodía, el atardecer y la noche se ven bien en el renderer con el que sale el juego, con su frame rate en el destino más lento.
- Nada más en el juego gira el sol ni escribe la luz y la niebla del Environment.
- Nada de reglas del juego dentro de `addons/sky_kit`.

## Antipatrones

- Un shader de cielo propio del juego que usa `TIME`: vuelve a renderizar los reflejos en cada frame.
- Dos dueños del sol (un script y el ciclo del día).
- Las recetas o paletas del kit editadas en vez de una copia.
