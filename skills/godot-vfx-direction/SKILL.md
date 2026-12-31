---
name: godot-vfx-direction
description: >-
  Efectos con peso: una muerte, un poder, una captura o un final que hoy se ven planos, lineales,
  apagados o baratos. Dirección y recetas para un momento fuerte, 2D o 3D: cómo se anticipa, cómo
  pega y cómo se resuelve, con tiempos y curvas de arranque, lo que ya se probó y no anduvo, y código
  para copiar (algo que se cierra de golpe, aire caliente que separa los colores, un LUT dramático).
  Usar al diseñar un VFX, la muerte de un enemigo, un ataque que se tiene que leer, una aparición o
  un final; cuando pidan más impacto, dramatismo, anticipación, distorsión o "que se sienta el
  poder"; y si un efecto parece de la interfaz, una sacudida porque sí o una explosión genérica. Un
  golpe que no se siente en el cuerpo es godot-impact-direction; las piezas sueltas (shake,
  partículas), godot-juicy; el cuerpo que se mueve, godot-animation; la regla, godot-game-design.
---

# Godot — dirigir un efecto

Un efecto fuerte no es una partícula más grande: es una **escena de un segundo**, con quien se prepara, quien pega y lo que queda. Esta skill dice cómo dirigirla y con qué piezas se arma.

| Archivo | Cuándo |
|---|---|
| Este | Siempre: la idea, las reglas, el método |
| [recipes.md](recipes.md) | Al armarlo: cada pieza, sus números de arranque y cómo se arruina |
| [discarded.md](discarded.md) | **Antes de proponer algo**: lo que ya se probó y no anduvo, y qué fue en su lugar |
| [code/](code/) | Para copiar al juego: [snap_shut.gd](code/snap_shut.gd), [heat_tongues.gd](code/heat_tongues.gd), [heat_air.gdshaderinc](code/heat_air.gdshaderinc), [over_ground.gdshaderinc](code/over_ground.gdshaderinc), [dramatic_lut.py](code/dramatic_lut.py) |

De acá se copian la estructura y los tiempos. La paleta y las piezas salen de cada juego.

## 1. Los tres actos

| Acto | Qué pasa | Cuánto dura | Cómo se mueve |
|---|---|---|---|
| **Anticipar** | Va para el lado contrario: se abre antes de cerrarse, se encoge antes de saltar, se calla antes de romper | 0,15 a 0,2 s si lo hace el jugador, hasta 0,3 si además cierra un nivel; 0,5 s o más si es un enemigo y hay que leerlo; hasta 0,6 s de silencio antes de un final | Arranca rápido y se frena, como tomando aire |
| **Pegar** | Todo lo fuerte en el **mismo cuadro**: brillo, chispas, distorsión, color, sacudida, sonido, y la reacción del que lo recibe | 0,1 a 0,15 s de viaje, y un instante | Cada vez más rápido hasta el final (al cubo). Nunca llega frenando |
| **Resolver** | Se pasa apenas, tiembla y queda como terminó. Lo que se soltó se va por su cuenta: sube, cae, se enfría | 0,6 a 1,5 s | Cada cosa se apaga a su ritmo; nada se corta ni vuelve a empezar |

Si algo se siente flojo, casi siempre falta un acto. Los más olvidados son el primero y el último.

- **La fuerza es contraste.** Un golpe se siente por lo quieto que estaba todo antes. Subir la intensidad sin bajar lo de alrededor cansa y no pega. En un juego oscuro la quietud es un momento a oscuras; en uno claro, que se frene lo que se movía (el pasto, la música, las partículas).
- **Lineal es barato.** A velocidad pareja el ojo ve una propiedad cambiando de valor, no una cosa con masa. Impulso, aceleración, pasarse y volver: eso es masa.
- **Un instante, no una suma.** Si el brillo llega un poco antes que la chispa y la chispa antes que la sacudida, son tres efectos chicos. En el mismo cuadro son uno enorme.
- **Alguien lo recibe.** El enemigo se retuerce, el piso se ilumina, la niebla se prende, la cámara lo acusa. Sin reacción se lee como interfaz pegada encima.

## 2. Reglas

1. **Las mismas piezas en todo el juego.** Elegí de cuatro a seis (por ejemplo: hilo de fuego, brasas, aire que se tuerce, suelo que se tiñe), anotalas en `VISUAL.md` y armá con ellas cada efecto. Uno hecho con piezas nuevas desentona aunque sea lindo.
2. **Pegado a la cosa, no a la pantalla.** La distorsión y el fuego salen de un cuerpo, tienen su forma y lo siguen. Varias fuentes chicas y desparejas; nunca un círculo, una onda o un anillo perfecto que delate la técnica.
3. **Que se queme, pero que se lea.** Un núcleo pasado de blanco da poder; si el juego no tiene blancos así, el máximo de su propio brillo. Lo que no se puede perder es la silueta de lo importante. Contra un fondo claro el brillo se guarda solo ([Contra algo claro](recipes.md#9-contra-algo-claro)).
4. **El aviso va limpio.** Cuando el jugador tiene que reaccionar no hay destellos, ni distorsión fuerte, ni cambio de color: un destello tapa cualquier cambio que ocurra a la vez. El espectáculo va con el golpe y después.
5. **Qué viene y cuándo son dos señales.** Una pose sostenida dice *qué*; un gesto de cuerpo entero dice *ahora*, siempre a la misma distancia del golpe (0,35 a 0,45 s). Con menos de 0,3 s casi nadie llega a reaccionar.
6. **El botón contesta en el acto.** La anticipación de algo que hace el jugador no demora la respuesta: en el cuadro en que aprieta ya se mueve, suena o brilla algo. Lo que espera es el golpe.
7. **Para un solo lado.** Lo que se arranca, se arranca hacia un lado; lo que se quema, sube; lo que pesa, cae. Unas chispas pueden salir de toda la vuelta, pero desparejas: lo que sale parejo hacia todos lados se lee como una explosión genérica.
8. **El color también puede actuar.** Una gradación que cambia en el golpe, de una, y vuelve despacio. No siempre suma: mostrala con y sin antes de dejarla ([LUT dramático](recipes.md#5-lut-dramático)).
9. **Nada queda huérfano.** Lo que tuerce el aire se apaga con el fuego que lo causa. Una mancha de color flotando sola medio segundo después arruina todo lo anterior.
10. **No le saca el control al jugador ni le hace mal.** Ni la cámara, ni el tiempo frenado más de lo justo (0,1 a 0,25 s). Si el momento cierra un nivel, el control lo saca el juego, no el efecto (§6). Sacudida, distorsión y apertura de lente llevan su opción para bajarlas: marean. Nunca más de tres destellos de pantalla en un segundo: pueden dar una convulsión ([W3C](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html)).

## 3. El método

1. **Escribí la ficha** antes de tocar un nodo, y mostrásela a quien dirige el juego:

   ```
   Momento:    qué pasa y qué tiene que sentir quien juega
   Anticipa:   qué va para el lado contrario · cuántos segundos
   Pega:       qué ocurre en ese único cuadro · quién lo recibe y cómo reacciona
   Resuelve:   qué se pasa y tiembla · qué se suelta y hacia dónde · en cuánto se apaga cada cosa
   Suena:      qué crece antes · qué se calla · qué pega · qué queda
   Piezas:     cuáles de las que el juego ya usa
   Se lee:     qué no puede quedar tapado
   ```

2. **Mirá qué hay hecho**: los efectos aprobados del juego, y los kits ([godot-kits](../godot-kits/SKILL.md)). Fuego, FireKit; pantalla que se tuerce y LUT, FilterKit; desenfoque y ondas, PostKit; tajos y trazos, StrokeKit. Con la ficha aprobada, el árbol de archivos (`[+]` / `[~]` / `[-]`) y su OK, como en cualquier corte.
3. **Armá primero el movimiento, en gris**: lo que pega, quien lo recibe, y un sonido seco de prueba en el golpe. Si con formas lisas y las curvas puestas no pega, el fuego no lo salva.
4. **Sumá de a una pieza**, en este orden: luz en el entorno, fuego o material, copias, chispas, distorsión, color, y al final cámara y tiempo. Pará cuando agregar una más ya no cambia lo que se siente.
5. **Miralo cuadro por cuadro**, no en vivo ni en una sola foto. Sacá de 12 a 20 capturas, más seguidas alrededor del golpe, y ponelas en una hoja con el efecto anterior al lado. Ahí se ven el tramo lineal, la mancha que quedó, el cuadro quemado. Después, una pasada a velocidad normal. **Y no solo el golpe:** anotá cuánto ocupa en pantalla, en grados o en alturas, desde que aparece hasta que se va. Lo que vuelve a crecer se ve ahí, no en las fotos del golpe.
6. **Probalo en el peor lugar**: contra el fondo más claro, de lejos, de muy cerca, moviendo la cámara.
7. **Mostrá con y sin** lo dudoso, el mismo cuadro. Elegir entre dos fotos es fácil; opinar sobre una, no.
8. **Lo que rechazaron se anota** en los no-goals de `VISUAL.md`, con el motivo. Es lo que más sirve en el efecto siguiente.

Cada número va en un `@export` agrupado por acto (anticipación, golpe, lo que queda), con su fila en `docs/tuning.md`: así se ajusta jugando. Un `SnapShut` ya trae los suyos agrupados: va en un grupo de tiempos, arriba de los otros.

## 4. Según lo que te digan

| Dicen | Suele ser | Probá |
|---|---|---|
| «Le falta peso» | No hay silencio ni reacción | Un respiro a oscuras antes; que retroceda, caiga, hunda la cámara. Si es un golpe a alguien, [godot-impact-direction](../godot-impact-direction/SKILL.md) |
| «Va lineal», «muy plano» | Falta impulso, o frena al llegar | [Cerrarse de golpe](recipes.md#1-cerrarse-de-golpe) |
| «Está apagado» | El núcleo no llega a quemarse, o la bruma lo come de lejos | Subir el centro, no todo; compensar por distancia |
| «Parece de la interfaz», «fuera de lugar» | No ilumina nada, no lo tapa nada, está siempre igual | Que alumbre piso y niebla, que se hunda detrás de las cosas, que aparezca solo cuando sirve |
| «Parece barato» | Se ve la forma de la técnica: un círculo, un cuadrado, una lámina | Partirla en varias fuentes desparejas pegadas al cuerpo |
| «Vuelve a agrandarse» | El rebote es grande, reaparece, o crece porque se acerca | [Una sola vez, y con tope](recipes.md#1-cerrarse-de-golpe) |
| «Se corta contra el piso» | Está medio enterrado y el suelo lo tapa en línea recta | [Medio enterrado](recipes.md#3-fuego-que-se-deshilacha) |
| «Es un shake» | Movimiento al azar sin causa | Sacarlo, o darle dirección: para dónde pegó |
| «En cámara lenta» | Los tiempos parejos | La mitad de tiempo al viaje, el doble a las pausas |
| «Está de más» | Dos efectos compiten por el mismo instante | Sacar uno. Casi siempre el que explota |
| «No se entiende qué pasó» | El destello tapó la señal | Regla 4: limpiar el aviso, mover el espectáculo al golpe |

## 5. Listo cuando

- Se puede señalar en la hoja de capturas dónde empieza cada acto.
- Todo lo fuerte cae en el mismo cuadro, y alguien o algo del mundo reacciona en ese cuadro.
- Dos segundos después del golpe no queda nada en el aire. Lo que cayó puede terminar de apagarse en el suelo.
- Lo que se cerró o se apagó no vuelve a crecer ni a aparecer en lo que queda del momento.
- Contra el fondo más claro se sigue leyendo la silueta.
- Al lado de los otros efectos del juego parece de la misma familia.
- El costo está medido: milisegundos por cuadro con y sin el efecto, en el peor momento y en la máquina más floja.
- Con sacudida, distorsión y destellos apagados en las opciones, el momento se entiende igual.

## 6. Con las otras skills

| Pregunta | Quién contesta |
|---|---|
| ¿Cómo se siente este momento entero? | Esta |
| ¿Qué pasa en el instante en que un golpe toca un cuerpo? | [godot-impact-direction](../godot-impact-direction/SKILL.md): el segundo acto, en detalle |
| ¿Cómo hago una sacudida, un freno, una tanda de partículas? | [godot-juicy](../godot-juicy/SKILL.md): las piezas sueltas. Un botón o una moneda no necesitan ficha |
| ¿Cómo se mueve el cuerpo del que ataca o recibe? | [godot-animation](../godot-animation/SKILL.md) |
| ¿La mecánica avisa bien, es justa, paga? | [godot-game-design](../godot-game-design/SKILL.md) |

Los eventos (`hit`, `died`) los emite el juego. El efecto solo escucha y nunca decide reglas. Si después viene algo (se cierra el nivel, aparece un cartel), el efecto avisa con una señal que terminó (`settled`) y el juego decide qué sigue, con un tope de tiempo por si nunca llega. En multijugador cada máquina dibuja el suyo cuando le llega el evento.

## 7. De dónde sale

De un juego de terror en primera persona, 3D, en Forward+, casi todo de noche: ahí se probaron, jugando, los tiempos, las recetas y los descartes. Lo que no quedó en ese juego lo dice su receta: el LUT dramático. Del kit son las reglas del botón (6) y de los destellos por segundo (10), la receta del sonido, y lo que se dice para 2D y para un juego claro.

En un juego 2D alegre se probó una sola vez, midiendo cuadro por cuadro y sin verlo: sirvieron los actos, el cuadro único y los descartes; hubo que rehacer las medidas y la luz. Sin probar: uno visto desde arriba, un teléfono, la web.
