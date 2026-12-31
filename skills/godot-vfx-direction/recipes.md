# Recetas

Los números son de arranque: van a `@export` y se ajustan jugando. Los metros valen para algo del tamaño de una persona, visto a 3 o 6 metros en primera persona. Más grande o más lejos, escalalos juntos. En 2D, o con otra cámara, pasalos a alturas de pantalla: un metro ahí es cerca de un séptimo del alto.

1. [Cerrarse de golpe](#1-cerrarse-de-golpe) · 2. [Copias en el camino](#2-copias-en-el-camino) · 3. [Fuego que se deshilacha](#3-fuego-que-se-deshilacha) · 4. [Aire que se tuerce](#4-aire-que-se-tuerce) · 5. [LUT dramático](#5-lut-dramático) · 6. [Resistirse, callar, romperse](#6-resistirse-callar-romperse) · 7. [Destellos](#7-destellos) · 8. [Cámara y tiempo](#8-cámara-y-tiempo) · 9. [Contra algo claro](#9-contra-algo-claro) · 10. [Un ataque que se lee](#10-un-ataque-que-se-lee) · 11. [Sonido](#11-sonido)

## 1. Cerrarse de golpe

Para algo que atrapa, encierra, marca o vuelve a su dueño: un aro, un escudo, una mano, una mira. Código, 2D o 3D: [snap_shut.gd](code/snap_shut.gd), con sus números en el inspector.

| Tramo | Cuánto | Forma |
|---|---|---|
| Toma impulso: se **abre** un 12 % de lo que tiene que recorrer | 0,16 s | `sin`, se frena al final |
| Se cierra | 0,13 s | al cubo, cada vez más rápido |
| Se pasa un 5 % y tiembla | ~0,5 s | `exp(-8t) · cos(30t)`. Con un 20 % se lee como que vuelve a crecer |

- En el cuadro en que cierra: brillo, chispas, distorsión ×5 (baja en 0,6 s), color, y **el atrapado se retuerce ahí**, no cuando se cargó.
- La posición también viaja con la curva. Si solo cambia el tamaño, parece un zoom.
- **Se cierra una sola vez.** Queda chico hasta que termina el momento. Si vuelve a su dueño o reaparece grande, parece que falló.
- **Con tope en pantalla.** Algo cerrado sobre un enemigo que se acerca vuelve a crecer solo. Achicá el radio con la distancia, hasta lo que rodea el cuerpo: `clampf(tan(deg_to_rad(14.0)) * distance, body_radius, shut_radius)`.
- **Si se mete en algo** (la mano, el arma, un cofre), `overshoot` en 0, o lo atraviesa: el que tiembla y se enciende es quien lo recibe, con `tremble_at()`.
- **Si arranca cerca** (algo que se junta al tocarlo), el 12 % no se ve: subí `gather` hasta 0,5.

**Se arruina** con un `lerp` hacia el destino en cada cuadro: arranca rápido y llega frenando, justo al revés.

## 2. Copias en el camino

Mientras viaja, deja de 3 a 5 copias quietas de sí mismo que se apagan en 0,3 s (brillo = lo que queda, al cuadrado). Muestran la velocidad sin desenfoque y llenan los pocos cuadros que dura el viaje. Son mallas o sprites iguales con `top_level = true`, creados una vez y reusados en ronda. En un viaje de menos de un cuerpo no hacen falta.

**Se arruina** si siguen fuera del viaje: ensucian.

## 3. Fuego que se deshilacha

El fuego que convence es el que **recuerda dónde estuvo**: las llamas quedan atrás y suben desde ahí. Eso es [FireKit](../godot-fire-kit/SKILL.md), con aros, trazos, dibujos y cuerpos; no lo escribas a mano.

- **Sube y se enfría.** Pegado al cuerpo mientras vive. Al morir se despega a 2 a 4 m/s y tarda unas seis veces más en enfriarse: ahí se ven las lenguas.
- **De un solo tono.** Blanco solo en el núcleo, después el color del juego, después casi negro.
- **Alumbra.** Una luz en el mismo lugar, con el mismo temblor. El suelo teñido es la mitad del efecto.
- **De lejos se apaga** si hay bruma: se lo come. Sumale un 20 % de brillo por metro, y mirá que no se queme.
- Si dibuja algo (una runa, un símbolo), que el fuego nazca del trazo y se suelte de él: ni el dibujo solo, ni una llama que lo tapa.
- **Medio enterrado**, a la distancia de un cuerpo que pisa el suelo: el piso corta las llamas en una línea recta. En un shader propio, apagá la prueba de profundidad y compará a mano con [over_ground.gdshaderinc](code/over_ground.gdshaderinc): deja pasar el suelo, y lo demás sigue tapando. Los nodos de FireKit no lo hacen: subilos hasta que apoyen.

**Se arruina** con llamas del mismo largo y al mismo ritmo, o con un fuego que no alumbra nada.

## 4. Aire que se tuerce

El aire caliente se ve porque corre los colores: el rojo se dobla más que el azul. Dos maneras, que se suman. Son para 3D; en 2D, lo que deforma la imagen es [StrokeKit](../godot-stroke-kit/SKILL.md), o nada:

| | Qué tuerce | Cuándo |
|---|---|---|
| [heat_air.gdshaderinc](code/heat_air.gdshaderinc), en el shader de la llama | Lo opaco de atrás | Una llama con shader propio. Barato |
| [heat_tongues.gd](code/heat_tongues.gd), con [FilterKit](../godot-filter-kit/SKILL.md) | Toda la imagen, brasas y lluvia incluidas | El golpe, la muerte, el poder |

- **La forma es todo.** Varias fuentes chicas (de 3 a 8), en los huesos de un cuerpo o subiendo como lenguas, cada una a su ritmo, con el borde deshilachado. Una sola fuente es un círculo y se nota siempre.
- **Contra algo liso no se ve**: niebla pareja o cielo no tienen nada que torcer. Que pase por delante de un borde, una luz, el suelo, o el propio fuego.
- **En blanco y negro**, los colores que separa FilterKit quedan (los guarda hasta después de su `mono`). Los que separa un material de la escena se vuelven grises.
- **Se va con el fuego** (0,7 s; `heat` en `heat_tongues.gd`). Si dura más, quedan manchas azules y amarillas flotando.
- Cuidá lo que el jugador tiene que leer o usar: que ahí el aire no hierva (nada a menos de 1,5 m, entero a 2,5 m).

Fuerzas de arranque, con 1 como «se nota»: en reposo 0,35 · ardiendo 0,8 · apuntada 1,8 · atrapada 3,2 · muriendo 5,5.

**Se arruina** con un `ScreenFilter` cuyo estilo no deforma (`warp_bend` y `warp_smear` en 0): no se ve nada.

## 5. LUT dramático

**Para probar, no para dar por hecho:** en el juego del que sale esta skill se armó, anduvo, y quien dirige prefirió dejar la imagen de siempre. Mostralo con y sin.

Un LUT para los momentos fuertes: [dramatic_lut.py](code/dramatic_lut.py) (Python con numpy y Pillow; preguntá antes de instalarlos). Negros cerrados, claros duros, y el color del juego más hondo; lo casi gris, gris del todo. La tira va en `lut_picture` de FilterKit, por `overrides`.

- **Entra de una** en el cuadro del golpe y **se queda en 0,6** mientras dura la tensión. Vuelve en medio segundo o más.
- **El juego no tiene un LUT de siempre:** mové `lut_strength`.
- **Ya tiene uno:** el filtro mezcla un LUT con la imagen, no un LUT con otro. Hacé en la carga unas 10 tiras intermedias entre el de siempre (a la fuerza que usa el juego) y el dramático, y cambiá de una a la otra: no se ve el salto. En GDScript cuestan una décima de segundo.
- Si con y sin se parecen, es tímido: empujalo hasta que se note y recién ahí bajalo un poco.

**Se arruina** usándolo para todo. Si está siempre, deja de ser dramático.

## 6. Resistirse, callar, romperse

Para una muerte o un final. Es ritmo antes que efecto:

| Momento | Segundo | Qué se ve |
|---|---|---|
| Se resiste | 0,04 · 0,42 · 0,72 | Tres tirones **desparejos**. Cada uno la levanta, la hace retroceder y le come un pedazo más |
| Se calla | 1,0 a 1,58 | Todo se oscurece, y el sonido también. Una pose extrema y sostenida: la cabeza atrás, el cuerpo que se estira un 25 % |
| Se rompe | 1,58 | El tiempo a 0,05 durante 0,13 s reales; la forma se desgarra **hacia un lado**; la lente se abre 9° |
| Cae | 1,58 a 1,86 | Rápido y sin gracia; se aplasta un 28 % contra el suelo; la cámara baja 5 cm |
| Se va | 1,86 a 3,2 | El fuego se le despega y sube torciendo el aire. Las brasas caen, y se apagan en el suelo |

- El silencio es lo que da peso. Sacalo y el resto parece un fuego artificial.
- Estirar el modelo solo no se lee: hace falta una pose que lo justifique.
- Es para un final. Un enemigo que muere cada diez segundos usa solo «se rompe» y «cae».

**Se arruina** si el final explota. Algo que pesa cae, y lo liviano sube.

## 7. Destellos

Chispas que saltan **de la forma**, no del centro: de toda la vuelta del aro, de donde tocó el suelo. Una sola tanda (`one_shot`, `explosiveness` 0,95), de 100 a 200, con velocidad radial despareja (1,5 a 6 m/s) y mucho freno, que mueren en 0,7 s enfriándose. Alargadas hacia donde van.

Si el golpe vino de un lado, que salgan más hacia el otro, y nunca por delante de lo que hay que leer.

**Se arruina** con más de eso juntas: son una bola blanca. Repartilas o bajales el brillo.

## 8. Cámara y tiempo

- **La lente cuenta la distancia.** Se cierra 4° mientras algo se te viene encima y se abre 8° de golpe cuando te salvás (sobre una lente de 75°). En 2D es el `zoom` de la cámara: +7 % y −13 %.
- **La sacudida tiene causa.** Fuerza al cuadrado, ruido suave, 0,3 s. Que algo pesado cayendo la **baje**, no la revuelva.
- **El tiempo frena para que se registre**: de 0,1 a 0,25 s reales, solo en el golpe que importa. Frená el efecto y a quien lo recibe (sus animaciones y partículas), como dice [godot-juicy](../godot-juicy/SKILL.md). Con `Engine.time_scale` se frena todo el juego: solo de a un jugador, en un final o en un golpe de los que se cuentan con los dedos. Volvé con una curva, contá con tiempo real (`create_timer` tiene `ignore_time_scale`) y devolvelo a 1 también en `_exit_tree()`: si la escena cambia en el medio, el juego queda en cámara lenta.
- **Con animación a pasos**, forzá una pose nueva en el cuadro del golpe (`step()` en el `Rotoscope` de RotoKit), y que el freno dure dos o más poses, o no se ve.

Para un golpe que alguien recibe, los números y el código de la cámara están en [godot-impact-direction](../godot-impact-direction/recipes.md#2-la-cámara).

**Se arruina** con las tres a la vez en cada golpe. Guardá la lente y el tiempo para los que importan.

## 9. Contra algo claro

El fuego se suma a lo que tiene atrás: el mismo que de noche queda perfecto, contra una niebla iluminada es una mancha blanca. `room_for_light()` de [heat_air.gdshaderinc](code/heat_air.gdshaderinc) mira la pantalla borrosa ahí atrás y dice cuánto bajar, en un shader propio. Con un nodo de un kit, bajá su brillo o su fuerza cuando lo que tiene atrás es claro.

**Si todo el juego es claro**, el brillo no tiene hacia dónde subir (en 2D, además, se corta en el blanco si `rendering/viewport/hdr_2d` está apagado). El contraste sale de otro lado: quietud antes, tamaño, velocidad, un color más lleno que el resto, y un borde oscuro alrededor de lo importante.

**Se arruina** bajando todo. Bajá el brillo que sobra (el que compensa la distancia); el núcleo quemado está bien.

## 10. Un ataque que se lee

| Fase | Cuánto | Qué |
|---|---|---|
| Acecho | libre | Ritmo desparejo. Ninguna pose de acá se parece a la del ataque |
| **Qué viene** | 0,5 s o más | Una pose sostenida que solo existe antes de ese ataque, con silueta propia |
| **Ahora** | 0,35 a 0,45 s antes del golpe | Un gesto de cuerpo entero, siempre a la misma distancia del golpe. Limpio: sin destellos |
| Golpe | 0,06 a 0,12 s | Una o dos poses. Todo el espectáculo empieza acá |
| Queda | 0,2 s o más | La pose final sostenida, que diga que terminó |

La regla (cuánto daño, cuánto castigo por errar) es la mecánica 9, «Peligro avisado», de [godot-game-design](../godot-game-design/SKILL.md).

**Se arruina** si se puede esquivar pero a veces erra solo: el golpe cae siempre, salvo que se esquive a tiempo. Probalo con teclas de verdad y con 0,25 a 0,4 s de reacción, con jugadores que caminan, corren, giran y dan la espalda, no solo quietos.

## 11. Sonido

Los mismos tres actos, con el oído. En un premio o una campana es la mitad del efecto. Es del kit: todavía no se probó en un juego.

- **Antes:** algo que crece o que aspira, corto, y **se corta** justo antes del golpe. Bajá la música y el ambiente (un `Tween` sobre el volumen de su bus), y devolvelos después, despacio.
- **En el golpe:** un solo ataque seco, en el mismo cuadro que lo demás. Si es grave, pesa; si es agudo, brilla. Sumar tres sonidos parecidos los ensucia.
- **Después:** la cola, que sigue sola aunque el dibujo ya terminó. Si el nivel se cierra, que el `AudioStreamPlayer` no esté en la escena que se va.
- Si se repite mucho, variá un poco el tono: `AudioStreamRandomizer`.

**Se arruina** si llega tarde: un archivo con silencio al principio alcanza. Recortalo.
