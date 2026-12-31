# Recetas

Los números son de arranque: se ajustan mirando, con la foto al lado.

## 1. Elegir los escaneos

De [Poly Haven](https://polyhaven.com/models), CC0: se usan y se modifican sin pedir permiso, también en un juego que se vende. Sirven los árboles y arbustos cuyas hojas son geometría suelta: **Take leaves** separa cada hoja y cada ramita, y busca de qué rama más grande cuelga. Bajalos a 2K: la forma pesa igual en todas las resoluciones.

- Probados: `tree_small_02` (hoja chica y verde, 110 MB), el que mejor da, e `island_tree_02` (hoja ancha y amarillenta, 56 MB).
- Largo de rama: de 0,6 a 1,5 m. Más corta, la copa pide demasiadas; más larga, se ve la tarjeta.
- El programa las ordena por llenas y chatas, pero **la última palabra es a ojo**, en la lámina chica. Dejá afuera las peladas y las que cuelgan para atrás.
- **Que se vea aire entre las hojas.** En las que andan bien, las hojas llenan de un 10 a un 20 % de la celda. Se arruina: con ramas muy tupidas, como las de `jacaranda_tree` (de 33 a 51 %), cada tarjeta parece una sola hoja gigante. El programa las pone primeras igual.
- `fetch_scans.py`, del kit, usa la API del sitio, que pide que cada programa diga su nombre: es `AGENT`, arriba en el archivo. Un juego o una herramienta que baje modelos **mientras corre** tiene además que decir que vienen de Poly Haven.

## 2. La lámina

Una fila por especie, una columna por rama, con el tallo abajo y al medio. Sin luz: solo el color, con una sombra apenas entre hojas. `cell_px` son los píxeles de cada rama: 512 alcanza si las copas están a más de 8 m; con arbustos que se miran de cerca, 1024.

`leaves.json` guarda cuántos metros mide cada celda: el tamaño de la tarjeta sale de ahí y no de un número inventado.

- Se arruina: hojas en rectángulos negros. Estos escaneos vienen recortados sobre negro, sin alfa; el programa toma lo negro por aire en los materiales con `leaves` o `twigs` en el nombre.

## 3. El árbol

**Grow** reparte puntos de luz en gajos y las ramas crecen hacia los que tienen más cerca. De ahí salen solos las horquetas desiguales, los codos y los huecos.

Una **selva**, con la copa fuera de cuadro:

| | Grande | Fino | Mediano | Inclinado |
|---|---|---|---|---|
| `tall` / `trunk` | 24 / 16 m | 18 / 12 m | 21 / 14 m | 17 / 12 m |
| `radius` | 0,27 | 0,12 | 0,19 | 0,17 |
| `wide`, `lobes`, `lobe` | 5,6; 10; 2,3 | 2,7; 6; 1,4 | 5; 10; 1,6 | 3,5; 7; 1,5 |
| `lights`, `step` | 2000; 0,30 | 900; 0,24 | 1500; 0,28 | 1000; 0,26 |
| Además | | | | `lean` 0,35 |

Una **arboleda**, y los arbustos de cualquiera de las dos:

| | Grande | Chico | Arbusto |
|---|---|---|---|
| `tall` / `trunk` | 12 / 7 m | 9 / 5,5 m | 2 / 0,9 m |
| `radius` | 0,18 | 0,14 | 0,025 |
| `wide`, `lobes`, `lobe` | 3,8; 11; 1,5 | 3; 10; 1,3 | 1; 9; 0,6 |
| `lights`, `step` | 1700; 0,26 | 1400; 0,24 | 600; 0,13 |
| Además | `crown` 0,35 | `crown` 0,35 | `stems` 5, `lean` 0,7, `crown` 0,05, `hang` 0,95, `card` 0,5, `wave` 0,1, `solid` 0, `group` `bush` |

Son los de `grove.tres`, el ejemplo del kit. Las hojas de los dos primeros empiezan a unos 4 m.

Un **parque**, con siluetas que no se repitan. Es lo que más ayuda: con un solo tipo de copa todos parecen sombrillas.

| | Roble, copa hasta abajo | Bajo, de tres troncos | Muy inclinado |
|---|---|---|---|
| `tall` / `trunk` | 10 / 5 m | 5 / 2,4 m | 11 / 7 m |
| `radius`, `stems`, `lean` | 0,28; 1; 0,05 | 0,09; 3; 0,3 | 0,18; 1; 0,55 |
| `crown`, `hang` | 0,35; 0,85 | 0,45; 0,75 | 0,35; 0,62 |
| `wide`, `lobes`, `lobe` | 4,6; 15; 1,7 | 2,2; 11; 1 | 3,6; 10; 1,5 |
| `lights`, `step` | 2400; 0,28 | 1500; 0,2 | 1700; 0,26 |
| Además | `wave` 0,3 | `wave` 0,2, `card` 0,8 | |

Todos con `full` 0,9 si son pocos; con 0,84 si se repiten. Uno alto y fino, tipo álamo, no sale bien: los gajos quedan separados.

- **Qué tan tupida** (`full`): de 0,82 a 0,84 para lo que más se repite, y hasta 0,9 para los pocos que se miran de cerca. Los últimos puntos son los caros: de 0,84 a 0,9 las hojas se duplican, y en un bosque se notan en los milisegundos. Una copa que se ve bien deja ver entre 6 y 15 % de cielo; con más de 18 % ya se nota rala. Si **Check** dice que no llega, faltan puntas (`lights` más alto) o ramas con más hojas.
- Otra `seed`, otro árbol. Dos o tres de cada uno alcanzan.
- `solid` es hasta qué altura frena el tronco: 2,4 m. Un arbusto, 0.
- El grosor de una rama sale de lo que carga: la suma de sus hijas elevada a 2,1.
- Las hojas van donde la rama mide menos de 2,6 cm de radio: una en cada punta, y después donde se ve cielo.
- Hojas compuestas y tupidas: tarjetas más chicas (`card` 0,6), o la copa se apelotona.
- **Derecho e inclinado del mismo tipo:** los mismos números y la misma `seed`, y cambiá solo `lean`.
- El pie se ve de cerca y el kit lo deja simple: raíces y contrafuertes son otro trabajo.
- Se arruina: bajar `lobes` a tres o cuatro en un árbol. Vuelven las bolas.

## 4. Al juego

**Grow** deja todo puesto: la importación de las texturas, dos materiales por grupo (`tree_bark.tres` y `tree_leaves.tres`) y cada `.glb` con los suyos y su choque. No hace falta una escena por árbol.

- **Los arbustos van en otro grupo** (`group`), con sus propios materiales: se mecen menos, y no se cambian por fotos a la distancia de los árboles. Con los mismos, desaparecerían ahí.
- **Una corteza propia.** Reemplazá `bark_color` y `bark_normal`. Tiene que repetirse: en los escaneos es la textura de las **ramas**, y la del tronco es un recorte desplegado que no sirve. La malla la repite cada 1,2 m.
- Si cambiás la importación a mano, dejá los mipmaps y **Preserve Alpha Test Coverage** en la lámina. Se arruina: sin mipmaps, las copas titilan apenas te alejás.

## 5. La luz de las hojas

- **Normal**: 60 % del gajo, 30 % de la copa entera y 35 % de la tarjeta. Ya viene en la malla. Se arruina: empujarlas hacia arriba, que aplana la copa. En promedio, la vertical tiene que andar entre 0,1 y 0,3; con 0,5 ya se nota.
- **Cuánto se ladea cada hoja** (`bumps`) sale de la lámina, según cómo está puesta la tarjeta y de qué lado se la mira.
- **Rojo del vértice**: cuánto cielo llega, de 0,3 a 1. Con un piso más bajo el corazón de la copa queda negro de día.
- **`see_through`** 1,5 de día. Lo que atraviesa brilla más mirando hacia la luz.
- **`through_tint`**: verde, (0,86; 1; 0,7). Más amarillo parece otoño.
- **De noche** (`night` = 1): casi gris y apenas azulado, y 45 % de la luz que atraviesa. Con la luna de atrás, sin esto las hojas quedan blancas con un filtro y flúor sin él. El juego lo escribe según la hora en todos los materiales del árbol: hojas, corteza y fotos.

### Una luz para empezar

| | Selva con bruma | Día limpio | Atardecer | Noche de luna |
|---|---|---|---|---|
| Sol: energía, color | 2; (1; 0,95; 0,86) | 3; (1; 0,95; 0,86) | 2,2; (1; 0,66; 0,4) | 0,9; (0,73; 0,82; 1) |
| Niebla (`fog_density`) | 0,012 | de 0,0015 a 0,004 | 0,0025, (0,86; 0,6; 0,42) | 0,012, casi negra |
| Tonos (`tonemap_mode`) | AgX | Filmic | Filmic | AgX |
| `night` | 0 | 0 | 0 | 1 |

El sol, de costado o de frente a la cámara, a unos 40° de alto (al atardecer, a 11°): con el sol a la espalda, las hojas quedan chatas. Con SkyKit o PostKit en el juego, mandan ellos.

## 6. El viento

- **El árbol**: se inclina con el cuadrado de la altura. `lean_m`, alrededor de 1 m en la punta de uno de 22 m (`tall_m`).
- **La rama**: `branch_flex` 0,16 m en la punta. El peso está pintado en UV2: 0 donde nace, 1 en la punta, y aparte los costados.
- **La hoja**: `leaf_flutter` 0,8. Corre un pedacito de la textura y ladea su normal, cada zona a su ritmo; `leaves_across` es cuántas hojas entran a lo ancho de la lámina.
- **El viento propio**: `wind_dir`, `wind_strength`, `lean_m` y `tall_m` van iguales en la corteza y en las hojas.
- **Con GrassKit**: copiá al juego `leaves_in_kits.gdshader`, `bark_in_kits.gdshader` y `tree_in_kits.gdshaderinc` de [code/](code/), y ponelos en los materiales en lugar de los del kit. Si el juego no tiene ImpostorKit, sacá su línea arriba de `tree_in_kits.gdshaderinc`. El viento pasa a ser el del pasto, y cuánto se inclinan es un `GrassSway` con los dos materiales en `materials`: `bend_m` 1, `height_m` 22 y `wobble_m` 0,15 en la selva; 0,4, 12 y 0,06 en la arboleda; otro para los arbustos, 0,15, 2,4 y 0,03. Tiene que haber un `GrassField3D` o un `GrassWindTicker` en la escena, y algo de la escena tiene que guardar los `GrassSway` (un `@export var sways: Array[GrassSway]`): uno que nadie nombra no se carga, y los árboles quedan quietos.
- **Con suavizado temporal** (TAA, FSR 2, MetalFX), Godot tiene que saber cómo se mueven las hojas o las mezcla con el cuadro anterior. Para eso está `float now = TIME;` en `vertex()`: no lo saques, ni cambies `TIME` por un reloj que escribe el juego. Con MetalFX al 50 %, la nitidez de un arbusto a 2,4 m da 0,22 así y 0,15 con un reloj propio; quieto, 0,24.
- Se arruina: que la ráfaga sea la misma para todos en el mismo cuadro. Tiene que viajar.
- **Algo que cuelga** (una liana, un cartel): una cuerda de siete puntos con peso en la punta. Dos que cuelgan juntas necesitan otro peso, otra resistencia, otro largo y un remolino propio, o se hamacan al unísono. Medilo: la correlación entre dos cualquiera debería andar por debajo de 0,3.

## 7. De lejos

- Entero hasta unos 26 m; después, fotos. En la web y en Mobile no hay fotos: usá los niveles de detalle de la importación y menos árboles.
- La cuenta que importa es **centímetros por píxel de la foto**: alto del árbol dividido por los píxeles de alto. Con 8 cm parece acuarela; con 4, no.
- Es mejor tener 24 lados y fotos grandes que 36 y chicas.
- Cambiar tinte u hojas obliga a sacarlas de nuevo.
- **La memoria de placa**: 24 × 3 fotos de 384 × 768 son cerca de 70 MB por árbol; de 256 × 384, 25 MB, y alcanza para una arboleda de 12 m. Cada árbol distinto suma lo suyo.

Con ImpostorKit, para árboles que se miran desde el piso: `sides` 24, `heights` 3, `lowest_deg` -40, `highest_deg` 0, `photo_px` 384 × 768. Además:

1. Sacá las fotos y dibujalas con `make_field()`, con los mismos lugares que los árboles ([godot-impostor-kit](../godot-impostor-kit/SKILL.md)).
2. Poné en los materiales de los árboles los shaders de [code/](code/) (receta 6): el árbol deja sus píxeles donde llega la foto. Sin GrassKit, sacá su línea arriba de `tree_in_kits.gdshaderinc`.
3. En `material` del `ImpostorSet`, un material con `far_trees.gdshader` y los mismos números que las hojas. Con el material común del kit, de noche los árboles de atrás quedan mucho más claros que los de cerca.
4. Si los dibuja un `PropField3D`, `hide_far()` no lo encuentra. Decíselo vos:

```gdscript
# `far_levels` es un PropTreeLevels, el de `levels` del campo.
far_levels.far_m = photos.from_m
far_levels.melt_m = photos.fade_m
for each: ShaderMaterial in [bark, leaves]:
	each.set_shader_parameter(&"impostor_from_m", photos.from_m)
	each.set_shader_parameter(&"impostor_fade_m", photos.fade_m)
```

- Comprobalo así: la misma vista con `from_m` en 3 y en 900. Con estos shaders, el brillo de las copas da igual de día y de noche.

## 8. Sólidos y plantados

- El tronco sale con su `StaticBody3D`, en tres pedazos que siguen la curva. Va en la capa 1; para otra, una escena heredada del `.glb` (clic derecho › **New Inherited Scene**) con otra `collision_layer` en `Solid1`, `Solid2` y `Solid3`.
- Con PropKit: `field.add(load("res://trees/tall.glb"), lugar)` en un `PropField3D` con `is_solid`, y `moved_m` en 2, que es cuánto los saca de lugar el viento. Las mallas se llaman `Wood` y `Crown`: las dos se dibujan hasta `far_m` (no las llames `Near`: para PropKit es «solo de cerca», y quedarían copas sin tronco). Los arbustos, en otro campo, sin `is_solid` y con sus `levels`: `far_m` 45, o 0 si forman un cerco que se ve de lejos.
- **Si algo toma la capa 1 por suelo** (el pasto de GrassKit, un navmesh), poné los troncos en otra: si no, el suelo sube al pie de cada uno.
- **Un cerco que no deje ver:** dos filas de arbustos, uno cada 1,3 m, con la segunda 1,1 m más afuera y corrida medio paso. Con `hang` 1,15, `crown` 0 y `full` 0,92, y hundidos 18 cm: las hojas empiezan a esa altura y se vería por debajo.
- Espaciado de 4 a 4,5 m con árboles de selva, de 5 m en una arboleda. A 3 m tapan la luna.
- **Cerrar los costados:** alrededor de los árboles sólidos, una franja de 40 m de ancho de árboles que son solo fotos (los lugares de más en `make_field()`, desde donde los de verdad ya son foto) y arbustos en el borde. Para 55 árboles sólidos en 26 m de radio: 420 fotos entre los 36 y los 75 m, y 90 arbustos entre los 20 y los 34.
- El fino, el doble que los otros. El inclinado, pocos: su ángulo se repite y se nota.
- Bien pegado al borde del camino no queda ninguna línea recta libre: lo que cruce entre los árboles tiene que ir esquivando de a pasos cortos.
