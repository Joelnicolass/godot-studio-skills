# Cambios de MistKit

## 0.4.0

- **Lomos:** la alfombra puede ondular como un mar de niebla. En `MistField3D`, grupo Billows: `billows` (cuánto sube y baja su tope), `billow_size`, `billow_stretch` y `billow_turn` (de qué tamaño, qué tan largos y hacia dónde corren), y `hollow` (cuánto más fina y oscura es entre dos). El viento los lleva.
- `shadow_depth` (1): cuán oscuras caen las sombras del sol sobre la bruma. En una alfombra espesa, con 1 parece nieve. Las luces `OmniLight3D` y `SpotLight3D` no cambian.
- **Tests:** 52. En el lab, `probe/billows_check.gd` mira lo que se dibuja.

Qué actualizar: nada. Todo viene apagado.

## 0.3.0

- **Bruma alta: `MistBanks3D`**, un hijo de `MistField3D`. Un `FogVolume` con su shader (`mist_banks.gdshader`): espesa en el suelo, cada banco con su altura, y rota en velos más arriba, así quien está parado en ella se ve por partes que cambian con el viento. Toma del campo el suelo, la ventana, el viento, la máscara y los surcos. `height`, `density`, `color`, `coverage`, `torn`, `bank_size`, `evolve`, `clear_near`. Solo Forward+, con la niebla volumétrica prendida. Medido en un juego (M4, 1600 × 900 a escala 0,75): menos de 0,5 ms sobre una niebla volumétrica que ya estaba prendida. Avisa en el editor si está corrido de su campo, si el renderer es otro o si el Environment tiene apagada la niebla volumétrica; la vista 3D muestra hasta dónde trepa.
- Ejemplo nuevo: `examples/banks/banks.tscn`.
- `MistField3D.direct_light` (1): cuánta luz directa toma la alfombra.
- `MistField3D.ground_texture()` y `drift()`: el suelo y el viento del campo, para otro shader.
- **Tests:** 50. `mistkit_lab/probe/banks_check.gd` mira lo que dibuja la bruma alta.

Qué actualizar: nada.

## 0.2.0

- **La caja donde se dibuja la bruma queda fuera de la iluminación global** (pedido en el lab de la pradera, con SDFGI). `MistField3D.gi_mode` (un `GeometryInstance3D.GIMode`, en Look) fija cómo la toman SDFGI, VoxelGI y LightmapGI, en el acto. **Disabled por defecto:** en 0.1.0 la caja era Static, el default del motor, y SDFGI tomaba sus caras como superficies, una tapa sobre lo que queda debajo de la bruma (en el lab de la pradera todo lo de abajo se volvía oscuro y frío). En Disabled la luz propia de la bruma es la luz ambiental del Environment (lo que se ve a través de ella sigue tomando la de la GI); Dynamic la ilumina con la luz de SDFGI sin que SDFGI tome la caja (un VoxelGI la toma en cada frame). Static devuelve el comportamiento de antes. Medido en Forward+ con SDFGI: una tapa opaca en Static oscurece lo que tiene abajo, en Dynamic o Disabled no; la bruma en Dynamic o Static toma la luz de SDFGI, en Disabled la que tiene con SDFGI apagado.

## 0.1.0

Primera versión:

- `MistField3D` (Node3D): bruma baja sobre el suelo que reacciona. Una simulación en la GPU (dos `SubViewport` que se turnan, una textura de `resolution` texels) guarda cuánta bruma hay en cada lugar, cuánto está levantada y su velocidad; las lleva con su velocidad y el viento, vuelve a llenar los surcos (`refill_seconds`), asienta la bruma levantada (`settle_seconds`) y calma los empujes (`calm_seconds`). Avanza a `sim_hz` (un frame que llega un poco antes igual avanza), nada fuera de la pantalla; hasta 16 efectos por paso, los más nuevos, cada uno pesado por la parte del paso que representó su frame.
  - El dibujo: una caja alrededor de la ventana, cada píxel marcha su rayo a través de la alfombra (`steps`) hasta la profundidad de la escena; una alfombra gruesa abajo que se afina hacia su tope, jirones de un ruido que lleva el viento, la ventana redonda (una elipse en su caja) con el borde deshilachado hacia adentro a lo largo de `edge_fade`. Un rayo deja de marchar cuando la bruma ya es opaca; con TAA o FSR 2 el dither de la marcha cambia en cada frame. Cámaras en perspectiva y ortográficas. Godot la ilumina como cualquier material (el sol y sus sombras, la luz ambiental, la niebla de la escena), en el medio de la bruma que cruzó el rayo y mirando hacia la pendiente de su tope; en Compatibility las caras de abajo de la caja suben hasta la bruma, donde ese renderer busca la sombra del sol. `receive_shadows` apagado: no le cae ninguna sombra (un segundo shader, `mist_draw_unshadowed.gdshader`, que no busca ninguna; el código está en `mist_draw.gdshaderinc`).
  - El suelo: rayos sobre los colliders de `ground_mask`, el impacto más bajo debajo de cada celda, así un poste o una roca asoman de la bruma (o `ground_from = FLAT`). **Read ground**.
  - Una ventana que sigue (`follow`: la cámara, el jugador) de a celdas enteras, y la bruma se queda donde está en el mundo; el suelo al que llega se lee de a unos cientos de celdas por frame (un salto de toda la ventana lo lee de una vez), y las celdas sin suelo toman la altura encontrada más cercana.
  - Bancos: `coverage`, `shape_texture` (el ruido del kit por defecto), `bank_size`, `evolve` (cambian de forma mientras el viento los lleva), `breakup`.
  - Una máscara (`mask`, un `MistMap`; `mask_outside` fuera de su área).
  - `stir()` (un frame), `play()` (durante los segundos de un efecto), `read_ground()`, `sim_texture()`, `is_drawing()`, `patch` (el núcleo). **Try** reproduce un efecto en el editor.
  - Avisos: escalado, inclinado, ningún collider debajo de la ventana, una máscara sin imagen. Nada se dibuja ni avanza en headless o en un servidor dedicado.
- `MistStirrer3D` (Node3D): aplica su efecto mientras se mueve a través de la bruma (su velocidad se mide en cada frame de física, con cualquier cuerpo; con `stir_in_wind`, también quieto en el viento, así la bruma fluye alrededor), y una vez con `play()` / **Play**.
- `MistPush` (Resource): un efecto: `clear`, `thicken`, `lift`, `drag`, `outward`, `swirl`, y mientras se mueve `heap` y `wake`; `seconds` cuando se reproduce. Sus montones y sus remolinos siguen cómo se mueve a través de la bruma (su movimiento menos el viento). Presets `walk`, `sweep`, `gust`, `whirl`, `plume`.
- `MistMap` (Resource): dónde puede haber bruma, una imagen gris sobre un área; `MistMap.new(area, metres, level)`, `grey_of(image)`, `paint()`, `fill()`, `value_at()`.
- `MistPatch` (RefCounted): la ventana, su suelo y los efectos que esperan, como datos puros.
- Editor: el menú «MistKit» (una máscara nueva sobre la ventana o sobre los colliders del suelo, llenar, vaciar, importar una imagen, mostrar la máscara, atajos) y el pincel **Mask** (Ctrl o la casilla **Erase** borra, `[` `]` el tamaño, `-` `=` la fuerza, la presión de un lápiz), cada trazo un paso del historial, las máscaras cambiadas guardadas al lado de la escena junto con ella; la ventana, el área de la máscara y el alcance de un agitador en la vista 3D.
- Ejemplos `minimal` (una alfombra alrededor de un poste, un caminante que da vueltas y salta, una ráfaga y un torbellino) y `roaming` (bancos sobre un campo de 160 m, la ventana siguiendo al caminante, un camino despejado por la máscara); `mistkit_lab` con los tests, un chequeo del editor, una sonda de capturas (cualquier altura de cámara, ortográfica, TAA) y una sonda de costo.
