---
name: godot-grass-kit
description: >-
  Pasto 3D, y árboles y plantas que se mecen con el viento; pasto pisado o manchado. Addon GrassKit:
  hojas en la GPU alrededor de la cámara, pintadas con pinceles en el editor, sobre los colliders
  del suelo; looks que cambian en el juego; un viento compartido que mece árboles, arbustos y maíz y
  lleva polen y hojas; copas de árboles iluminadas como un volumen (Fit crown) o por masas (Bake
  crown); claros, pisoteo que se recupera y manchas (sangre, pintura, nieve). Anda en la web. Usar
  para pasto, una pradera, flores, senderos en el pasto, plantas con viento, copas moteadas o
  /add-grass. No ubica árboles ni rocas (PropKit) ni hunde el suelo (GroundKit).
---

# Godot — pasto (GrassKit)

Addon `addons/grass_kit/` en el proyecto del **juego**. Referencia: `addons/grass_kit/README.md`; API por pieza: [api.md](api.md).

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project grass_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá el plugin **GrassKit**. Pedido acotado: `/add-grass`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **La persona pinta, el agente arma.** Dónde crece el pasto, los senderos, el pasto corto, el color del suelo y las manchas de flores se pintan a mano: seleccioná el GrassField3D y usá los pinceles arriba de la vista 3D (Grass, Height, Colour, Kind; Ctrl/Cmd borra, Shift suaviza, `[` `]` tamaño, `-` `=` fuerza). Nunca escribas esos mapas por código para el nivel de una persona; el agente agrega el campo, el look y los shaders, y le dice a la persona cómo pintar. El código pinta solo lo que el juego cambia en el juego (`ground.paint()` con un `GrassBrush`: una mancha quemada, un sendero gastado).
- **Un nodo, cuatro recursos.** Un `GrassField3D` en el origen con `ground` (GrassGround), `look` (GrassLook), `quality` (GrassQuality) y `wind` (GrassWind). Agregado en el editor se arma solo (`set_up()`: un suelo ajustado a los colliders, el look meadow, calidad media, un viento) y hornea cuando la escena está guardada.
- **Los looks son `.tres`.** Arrancá desde `addons/grass_kit/looks/` (meadow, autumn, lush, steppe, silvergrass); uno por bioma, estación o paleta. Tipos de hoja (`GrassMesh`: la hoja del kit o cualquier malla, texturas PBR, alpha scissor) mezclados por peso; un tipo con `map_name` crece donde lo pinta el pincel Kind, sumando sus hojas. Cambiar looks o valores son solo uniforms.
- **El viento es compartido.** Los árboles, las partículas y el suelo del juego lo leen con `#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"`. El clima fija `wind.strength` y `wind.direction`; los cambios entran mezclándose. Un mundo sin GrassField3D hace avanzar su viento con un `GrassWindTicker`.
- **Algo pesado que sacude el suelo es una ola.** `GrassWind.show_wave(center, radius, speed, height, width)` en cada cuadro mientras corre: el pasto, los árboles y lo que se mece con el kit suben y se doblan a su paso. El suelo se levanta aparte, con los mismos números (GroundKit tiene su propio `show_wave`). Solo presentación.
- **Los props se mecen con los shaders del kit, no con los del agente.** Árboles, arbustos, maíz, flores y alambrados usan `wind/sway_leaves.gdshader` / `sway_solid.gdshader`, o el shader propio del juego con `#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"` y `VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);`. Un shader propio lleva además `float now = TIME;` en su `vertex()`: sin esa línea, con TAA, FSR 2 o MetalFX las hojas dejan una estela. Cómo se mueve cada tipo es un `GrassSway` en el tipo del juego (`@export var sway: GrassSway`: `bend_m` en una ráfaga plena a fuerza 1, `height_m`, `wobble_m`, `wobble_hz`), nunca números en un material: en un MultiMesh, `GrassSway.prepare(multimesh)` y `sway.write_to(multimesh, i)` (el tronco y las hojas se doblan juntos); modelos solos, sus materiales en los `materials` del sway (él los escribe, también en el editor). El pie del modelo en su origen; props quietos. Con el `PropBatch3D` de PropKit, el juego conecta `batch.custom_data_of = func(prop, part): return <el tipo del prop>.sway.custom_data()`.
- **Una copa de tarjetas se ilumina como un volumen, con Fit crown.** Un árbol cuya copa son tarjetas de hojas se ve moteado; con `sway_leaves.gdshader` (o el shader propio del juego con `#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"`: `grasskit_crown_ball(VERTEX, MODEL_MATRIX)` y `grasskit_crown_spot(VERTEX)` en `vertex()` antes del viento, cada uno en un varying; `grasskit_crown_normal()` y `grasskit_crown_tint()` en `fragment()`), toda la copa tiene un lado de luz y uno de sombra. Sirve para cualquier modelo de árbol o arbusto de tarjetas. Un material de hojas por modelo de árbol; la persona selecciona el árbol (su malla, su instancia de un `.glb` o de una escena, un nodo de árboles, o varios juntos) y aprieta **Fit crown** arriba del inspector (escribe `crown_center` y `crown_size` en el material, se deshace). En un `.glb`, las hojas usan un material de copa propio con **Use External** en sus opciones de importación. Una arboleda armada en código: `GrassCrown.fit_node(node)`. El aspecto en el material: `crown_soften` (1), `crown_inner`, `crown_outer`. Nunca números de la copa escritos a mano en código, ni la copa en los datos propios del MultiMesh o en un instance uniform.
- **Un árbol grande que se ve de cerca va por masas, con Bake crown.** En vez de una sola bola, cada masa de hojas tiene su lado de luz y su sombra, horneadas en la malla: la persona selecciona el árbol, pone el tamaño de una masa en metros y aprieta **Bake crown** (la malla nueva queda junto a la escena; la importada no se toca; se deshace). Elegí así: matas chicas, sin copa; copas redondas, chicas o lejanas, **Fit crown**; árboles grandes o irregulares, de cientos de tarjetas, **Bake crown**, que además deja compartir un solo material entre muchos modelos. Un `.glb` instanciado se hornea al importar: **Import Script** = `addons/grass_kit/editor/grass_crown_import.gd`. Desde código, `GrassCrown.bake_node(tree, 1.2)`, en el editor o en una carga, nunca en medio del juego. Hojas que brillan con el sol atrás: `wind/sway_leaves_backlit.gdshader`. Los árboles hechos con [godot-vegetation](../godot-vegetation/SKILL.md) ya traen la luz de la copa en la malla: no los hornees, y prendé `WITH_GRASSKIT` en sus shaders para que lean este viento.
- **Partículas de viento debajo de la cámara.** `wind/wind_particles.tscn` como hijo de la Camera3D: polen, hojas y estelas en el espacio del mundo, a la deriva con el viento. La caja y cuántas se ven están en su raíz (`GrassWindParticles`: `box_center_m`, `box_half_m`, `amount_ratio`, que escala el ajuste de calidad del juego); el material de cada emisor guarda su aspecto (velocidades, tamaño, color). No el shader.
- **El suelo del juego incluye `grass_ground.gdshaderinc`.** `grasskit_ground_color(rgb, xz, grass_here)` toma el color del pasto bajo las hojas (`look.under_grass`, `under_relief`), queda en su sombra (`under_shade`) y se encuentra con el pasto lejano; `grasskit_painted_grass(xz)` muestra tierra en un sendero pintado; `grasskit_under_cover(xz, grass_here)` dice cuánto tapan el suelo las hojas, para apagar ahí su brillo y su relieve. Hojas que salen del suelo: `look.ground_tint = 1.0` (la raíz lleva el color del suelo sobre el suyo y su textura) y `look.ground_reach = 0.35` (hasta dónde sube el degradé). `color_texture` es el suelo *con* ese color: GrassKit ▸ Bake ground colour (`await field.bake_ground_color()`, el suelo en `ground.color_layers`) lo renderiza; un juego que renderiza su propia vista pone `field.ground_bake_view` (o llama a `GrassGlobals.write_bake_view(look, ground)` antes de que dibuje cualquier campo), sin escribir nunca él mismo los globales de GrassKit.
- **Un suelo por capas da el color sin renderizar nada.** `ground.set_layer_colors(splat_map, [color de cada capa])`, con `GrassGround.mean_color(texture)` para sacar cada color. Un suelo que no puede incluir `grass_ground.gdshaderinc` toma la sombra de contacto como imagen: `ground.shade_image()` (rojo, de 0 a 1), y el juego se la pasa. `sparse_cut` corta el pasto ralo de un borde pintado que se desvanece, para que no queden hojas sueltas.
- **El suelo son los colliders del juego.** «Bake ground» los lee (alturas exactas y normales); un juego con sus propios datos de altura llama a `ground.set_heights_image(image)` (rojo = metros; 4 veces más rápido que `set_heights(rect, sampler)`). `texel_size` de como mucho un cuarto de los triángulos del terreno; el inspector avisa cuando un horneado se agranda. El área sigue a los colliders (GrassKit ▸ Fit area) o a sus asas.
- **Un cambio en el juego es una llamada, no una reconstrucción.** Suelo: `field.ground_changed(position, radius)`. Look, paleta: asigná o editá el `GrassLook`. Calidad: asigná otro `GrassQuality`. Menú de opciones gráficas en Forward+: `sharp_in_wind` en la calidad y en cada `GrassSway` (apagado ahorra placa y deja una estela suave con TAA, FSR 2 o MetalFX). Apagado: `enabled = false`.
- **Los claros y el pisoteo son grupos.** `clearings` ({group, radius, soft}), nodos `GrassClear3D` (su señal `changed` para la flora del juego), `trample_group` (el ancho propio de cada cuerpo con `grass_trample_radius`), `trample_recover` para que el pasto se vuelva a levantar. El kit nunca nombra una clase del juego.
- **Lo que cae al pasto lo mancha con un `GrassStainMap3D`.** Un nodo por mundo, en el medio del área donde puede caer algo (`size_m`), y la última línea del `fragment()` del suelo del juego: `grasskit_ground_stain(world_position.xz, ALBEDO, ROUGHNESS, SPECULAR);` (hojas y suelo llevan la misma mancha). El juego dice qué y dónde: `stains.stain(kind, at, radius_m, strength, along)` (`along` es una dirección; su largo es cuánto se estira, nunca una velocidad), `stains.pool(kind, at, radius_m, grow_s)`, `stains.clear()`. Cada sustancia es un `GrassStain` (`.tres`; `stains/`: paint, blood, oil, snow, mud): color, `climb`, `wet`, `dry_s`, borde, `stay_s` / `fade_s`; por defecto queda para siempre. En red se mandan los datos de la llamada: la misma llamada da la misma mancha. Para probarla en el editor, los botones **Stain** y **Pool** del inspector. La sangre sobre un piso sin pasto es SpillKit.
- **Ningún kit depende de otro.** GrassKit no tiene red: cada peer dibuja el pasto desde el mismo suelo. No se dibuja nada headless ni en un servidor dedicado.
- **El costo son las hojas instanciadas.** Leé `field.stats` (hojas y draws, a la vista y por tipo) y la línea de costo de la calidad (botones Low / Medium / High en el inspector); bajá `density` o `radius` antes que cualquier otra cosa. Un tipo suma una draw por celda donde crece; las celdas despintadas no dibujan nada. Nada de `instance uniform` (WebGL). Con SDFGI o un VoxelGI las hojas quedan fuera de la GI (`quality.gi_mode` en Disabled, el default) y igual reciben su luz; con un LightmapGI, Dynamic las ilumina con sus sondas. La malla propia de un tipo con niveles de detalle pasa antes a ellos con un `quality.lod_bias` más bajo (1, el de Godot, por defecto).

## Árbol

```
World
├── Terrain              # colisión en la capa de ground.collision_mask
├── Grass                # GrassField3D (ground, look, quality, wind; sus celdas son internas)
├── Camp                 # en un grupo que nombra un GrassClearing
├── Stains               # GrassStainMap3D (size_m), si algo mancha el pasto
└── Units/…              # en trample_group
```

Arrancá desde `addons/grass_kit/examples/minimal_3d/minimal_3d.tscn` (lo mínimo: un piso con collider, un campo, y `floor.gdshader` con `grass_ground.gdshaderinc` para que el piso se encuentre con el pasto lejano) o `grass_3d/grass_3d.tscn`: su sendero, el pasto corto, las manchas de flores y la mancha seca se pintaron con los pinceles.

## Qué va dónde

| Kit | Juego |
|---|---|
| Hojas, celdas, tiers, el shader, la forma del viento | Qué significa el pasto (esconder, frenar), el clima que fija el viento |
| Leer el suelo (rayos o alturas), los pinceles y sus mapas | El terreno y cuándo cambia; lo que pinta la persona |
| Looks, presets de calidad, `enabled` | El menú de opciones y qué look usa un bioma |
| Claros y pisoteo por grupo | Qué nodos están en esos grupos |
| Las manchas: el mapa, el borde, cómo se secan y se van | Qué mancha, dónde cae, de qué tamaño y cuándo se limpia |

## Listo cuando

- El campo no muestra avisos; `<escena>_grass_ground.res` está junto a la escena; el pasto se ve en el editor alrededor de la vista 3D.
- La persona sabe cómo pintar: seleccionar el campo, elegir un pincel, pintar, Ctrl borra, guardar la escena.
- F6: pasto alrededor de la cámara, nada en senderos pintados, en los claros ni en pendientes pasado `slope_fade`; hojas que se doblan alrededor de las unidades que pisan y se vuelven a levantar detrás.
- `print(field.stats)` y el costo de la calidad dan el costo; otro look cambia los colores con las mismas celdas; el viento se mezcla cuando cambia el clima.
- `godot --headless --path grasskit_lab --script res://addons/grass_kit/tests/grass_test_runner.gd` da `GRASSKIT TESTS PASS` (en el repo del kit).

## Anti-patrones

- Escribir como código o texturas generadas los senderos, las manchas de flores o las zonas peladas de una persona: los pinta con los pinceles, y los puede cambiar.
- Una malla de pasto por hoja o por mata como nodos: miles de draw calls en vez de unas pocas celdas.
- Reconstruir el campo para cambiar el color o el viento: cambiá el look o el viento.
- `alpha_scissor` en hojas comunes: opaco cuesta menos; dejalo para pétalos y tarjetas.
- Un shader del juego que declara sus propios uniforms de viento en vez de incluir `grass_wind.gdshaderinc`: el pasto y los árboles se mecen por separado.
- Mezclar la normal de la copa en `vertex()`, o leerla después del viento: el dorso de la mitad de las tarjetas sale al revés, y la luz parpadea con el vaivén. Usá `grass_crown.gdshaderinc` tal cual.
- Un material de hojas compartido por árboles de formas distintas, o por las hojas de un modelo en objetos con orígenes distintos, con una copa: la copa es del modelo, un material por modelo (o las hojas juntas en un objeto).
- **Bake crown** en un material con `bend_from_color`: usan el mismo rojo del color de vértice, así que el kit no lo hornea.
- Hornear un mapa enorme con texels de 0,5 m: subí `texel_size` (un cuarto de los triángulos alcanza) o escribí las alturas con `set_heights_image`.
- Decals o quads para manchar el pasto: no siguen a las hojas y la sangre queda flotando. Usá `GrassStainMap3D`.
- La capa del terreno fuera de `ground.collision_mask`, o unidades dentro de ella: el horneado lee la altura equivocada.
- Mover el GrassField3D fuera del origen.
- Hundir el suelo con el pisoteo o con manchas: el pisoteo dobla hojas. Las huellas en el barro o la nieve son de [godot-ground-kit](../godot-ground-kit/SKILL.md) (Forward+); el juego le pasa `ground.shade_image()` para la sombra del pasto.
