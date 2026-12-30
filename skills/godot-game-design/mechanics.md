# Las 20 mecánicas

Las mecánicas, sus números y los juegos de referencia salen de la serie «Game Mechanics That Make Games Fun», 20 láminas de **@Aiazujeta**. El texto es propio de este kit.

Cada ficha tiene dos partes:

- **De la serie:** la regla, un ejemplo con números, cómo armarla (a, b y c), un pedido listo para una IA, un juego que la usa y cómo se arruina.
- **Agregado del kit:** «Diseño» (qué loop, qué gancho, qué cuidar), «En Godot» y «Se prueba».

Los números son de arranque. En el juego viven en un `@export` o en su `.tres`, con su fila en `docs/tuning.md`.

Índice: [1 Riesgo](#1-riesgo-y-recompensa-risk-and-reward) · [2 Suerte](#2-tentar-a-la-suerte-press-your-luck) · [3 Combo](#3-el-medidor-de-combo-the-combo-meter) · [4 Timing](#4-timing-perfecto-perfect-timing) · [5 Una de tres](#5-elegir-una-de-tres-pick-one-of-three) · [6 Sinergia](#6-sinergia-synergy) · [7 Contras](#7-contras-claras-hard-counters) · [8 Un recurso](#8-un-recurso-dos-usos-one-resource-two-uses) · [9 Aviso](#9-peligro-avisado-telegraphed-danger) · [10 Pico](#10-el-pico-de-poder-the-power-spike) · [11 Remontada](#11-la-remontada-the-comeback) · [12 Espacio](#12-el-espacio-que-se-cierra-the-closing-space) · [13 Cerca](#13-estuviste-cerca-so-close) · [14 Reintento](#14-reintento-al-instante-instant-retry) · [15 Sorpresa](#15-la-recompensa-sorpresa-the-surprise-reward) · [16 Fantasma](#16-corré-contra-tu-fantasma-race-your-ghost) · [17 Atajo](#17-el-atajo-oculto-the-hidden-shortcut) · [18 Tensión](#18-tensión-y-descanso-tension-and-release) · [19 Herramientas](#19-herramientas-que-abren-el-mundo-tools-that-open-the-world) · [20 Sistemas](#20-sistemas-que-chocan-systems-that-collide)

---

## 1. Riesgo y recompensa (Risk and Reward)

**La regla.** Ir por lo peligroso rinde más que ir por lo seguro. Nadie está obligado, y ahí nace la tensión: el miedo lo eligió el jugador.

**Con números.** Dos rutas que llegan al mismo lugar. La tranquila rodea, tarda más y deja 1 moneda. La directa pasa por tres grupos de pinchos, es más corta y deja 3.

**Al armarla**
- a) **La segura alcanza.** El nivel se termina sin tocar el peligro; se tarda más, y nada más.
- b) **Premio y peligro, juntos.** Con la moneda lejos del pincho, nadie siente que la ganó por valiente.
- c) **A la vista antes de decidir.** Las dos rutas se ven desde la bifurcación. Un golpe imposible de prever no es un riesgo, es mala suerte.

**Para pedirla.** «Sumá a cada tramo seguro una alternativa peligrosa: más corta y con unas tres veces más premio. Desde donde se elige se tienen que ver el peligro y lo que paga.»

**Un juego que la usa.** *Burnout*: el turbo se carga yendo por el carril contrario.

**Cómo se arruina.** Si el riesgo paga demasiado, la ruta segura queda de adorno.

**Diseño.** Escala: encuentro. Gancho: codicia. La decisión pasa *antes* de entrar (en la 2 se repite adentro). Lo seguro cuesta tiempo, nunca la partida. Lo mejor es que el premio sirva para el próximo riesgo: en *Burnout* el turbo te hace ir más rápido, y más rápido es más peligroso. Ahí el loop se cierra solo.

**En Godot.** Perillas: `reward_ratio = 3.0` y el tiempo de cada ruta. Desde el punto donde se elige, la cámara tiene que ver el peligro y el premio: sacá una captura parado ahí.

**Se prueba.** En varias partidas se usan las dos rutas. Si casi siempre es la misma, mové el premio, no el peligro.

---

## 2. Tentar a la suerte (Press Your Luck)

**La regla.** En cada paso, la misma pregunta: guardar lo juntado, o jugárselo entero por un poco más.

**Con números.** Un pozo que se duplica: 10, 20, 40, 80, 160. Si el paso siguiente sale mal, vuelve a 0. Cuanto más hay, más tienta seguir y más se sufre la caída.

**Al armarla**
- a) **El próximo paso suma más que el último.** Si todos valen igual, conviene guardar enseguida.
- b) **Guardar, a mano.** Alcanza con apretar un botón, sin lugares ni momentos prohibidos.
- c) **La caída se lleva el pozo entero.** Con un premio consuelo deja de ser una apuesta.

**Para pedirla.** «Separá el puntaje en dos: el que está en juego y el guardado. El primero crece cada vez más rápido con los aciertos, y un botón lo pasa al segundo cuando el jugador quiera. Un golpe antes de eso lo deja en cero.»

**Un juego que la usa.** *Tony Hawk's Pro Skater*: la cadena de trucos se cobra al caer parado; una caída la borra.

**Cómo se arruina.** El juego guarda solo, sin preguntar. Desaparece la única decisión que había.

**Diseño.** Escala: de momento a encuentro. Gancho: codicia. La misma pregunta se repite y cada vez pesa más, sin contenido nuevo. Si el pozo se duplica, seguir conviene mientras la chance de fallar sea menor que la mitad: el riesgo también tiene que subir con cada paso, o la respuesta es siempre "seguí". Guardar cuesta algo chico (un segundo quieto, cortar la racha) para que no se haga a cada rato.

**En Godot.** Dos números separados y a la vista: el pozo y lo guardado. Señales `pot_changed`, `pot_banked`, `pot_lost`. Perillas: el crecimiento por paso (`2.0`) y cómo sube el riesgo.

**Se prueba.** El jugador duda en voz alta. Mirá a qué altura guarda: si es siempre la misma, la curva de riesgo está mal.

---

## 3. El medidor de combo (The Combo Meter)

**La regla.** Parar cuesta. Hay una cuenta regresiva, y lo único que la recarga es volver a acertar.

**Con números.** Cuatro golpes seguidos llevan el multiplicador de ×1 a ×4, y con cada uno el reloj vuelve al máximo. El quinto no llega: el reloj toca cero y la cadena se pierde. Golpes que solos valían poco pasan a ser una racha.

**Al armarla**
- a) **Poco tiempo.** 2 segundos para arrancar; después se ajusta al tamaño del nivel.
- b) **Un acierto, dos efectos.** Recarga el tiempo y, en el mismo instante, sube el multiplicador.
- c) **La racha se ve y se oye crecer.** El número se agranda, el color se enciende y el sonido se vuelve más agudo.

**Para pedirla.** «Sumá un contador de combo con 2 segundos de vida. Todo golpe acertado lo recarga y aumenta el multiplicador; al agotarse, vuelve a empezar. En cada escalón el golpe suena un poco más agudo.»

**Un juego que la usa.** *Devil May Cry*: el rango de estilo pide ataques distintos para subir, y un golpe recibido lo baja.

**Cómo se arruina.** Alcanza con repetir el ataque más cómodo para sostenerla sin límite.

**Diseño.** Escala: momento. Gancho: impulso. Empuja hacia adelante sin decirlo. El reloj manda sobre el nivel: a 5 m/s, 2 segundos son 10 metros, y el próximo blanco tiene que estar más cerca que eso. Realimentación que amplifica: necesita un corte (el reloj, que te peguen). En un descanso (18), cobralo o congelalo.

**En Godot.** Un `Timer` de un solo disparo; `start()` en cada golpe lo reinicia. El tono: `pitch_scale = pow(2.0, step / 12.0)` sube un semitono por paso (`step` como `float`), con un tope. Contra la repetición: el mismo movimiento seguido rellena menos.

**Se prueba.** El jugador busca el próximo blanco antes de terminar con el actual. Repetir un solo ataque no sostiene la racha.

---

## 4. Timing perfecto (Perfect Timing)

**La regla.** Apretar sirve siempre. Apretar en el instante exacto sirve muchísimo más.

**Con números.** Una acción con cinco tramos seguidos. Muy pronto o muy tarde, nada. Cerca del momento, el daño común (1×). En el centro, una franja angosta que pega 3×. El botón es el mismo en los cinco.

**Al armarla**
- a) **Lo común alcanza para jugar.** Quien recién llega avanza sin acertar el centro.
- b) **La franja del centro, angosta.** Entre 80 y 120 ms para arrancar, y se corrige viendo jugar a otros.
- c) **El acierto se festeja.** Destello, sonido propio y un premio que se entiende sin leer.

**Para pedirla.** «La acción principal tiene que reconocer un acierto perfecto de 100 ms: triple efecto, con su destello y un sonido que no use nadie más. Fuera de esa franja sigue andando como ahora.»

**Un juego que la usa.** *Sekiro*: frenar la espada en el momento del choque le rompe la postura al rival.

**Cómo se arruina.** La señal no se distingue, ni a la vista ni al oído. Acertar pasa a ser adivinar.

**Diseño.** Escala: momento. Gancho: dominio. Es la forma más barata de darle techo a una acción: quien empieza y quien ya sabe usan el mismo botón. Va de la mano con la 9: el aviso del enemigo es la señal. El premio puede ser otra cosa que daño: abrir una guardia, frenar el tiempo, ganar energía (8).

**En Godot.** 100 ms son 6 ticks de física a 60 por segundo. Centrá la ventana en el instante del impacto, no en el inicio de la animación. Perillas: `good_window`, `perfect_window = 0.1`, `perfect_multiplier = 3.0`. Destello, hit-stop y sonido: `/add-juicy`.

**Se prueba.** Quien empieza avanza sin acertar un perfecto. Después de unos minutos, los perfectos son más frecuentes.

---

## 5. Elegir una de tres (Pick One of Three)

**La regla.** Tres mejoras que dan ganas, y lugar para una. Al final, no hay dos partidas parecidas.

**Con números.** Tres cartas sobre la mesa: +20 % de velocidad, +1 de daño, +1 moneda por enemigo. Se toma una, y las otras dos no vuelven.

**Al armarla**
- a) **Tres, y no cinco.** Con muchas opciones se lee en vez de jugar.
- b) **Que hagan jugar distinto.** Un comportamiento nuevo pesa más que un porcentaje.
- c) **El juego espera.** Se elige con la acción detenida, sin apuro.

**Para pedirla.** «Al terminar un nivel, detené el juego y ofrecé tres mejoras sorteadas, de las que se toma una. Buscá que cada una invite a otra forma de jugar, y evitá que las tres sean de la misma clase.»

**Un juego que la usa.** *Slay the Spire*: casi todos los combates cierran ofreciendo tres cartas.

**Cómo se arruina.** Hay una que conviene en cualquier partida. Las otras dos son decorado.

**Diseño.** Escala: intento. Gancho: autoría. Del ejemplo copiá la forma, no el contenido: sus tres cartas son aumentos de números, y el punto b pide comportamientos. "Tus balas rebotan" gana a "+20 %". Sirve también de descanso (18), y es la puerta de entrada a la sinergia (6): cada oferta debería tener algo que combine con lo que ya tiene.

**En Godot.** Cada mejora es un `Resource` con su tipo, sus etiquetas y su peso. Sorteá sin repetir con el `rng` de la partida, y volvé a sortear si las tres son del mismo tipo. La interfaz va con `process_mode = PROCESS_MODE_WHEN_PAUSED`. En multijugador no hay pausa: elegí en un lugar seguro.

**Se prueba.** Anotá qué se ofrece y qué se elige. Una que se elige casi siempre que aparece es la señal de que se arruinó.

---

## 6. Sinergia (Synergy)

**La regla.** Dos piezas flojas que, al cruzarse, hacen algo desmedido. El jugador cree que encontró un agujero en el juego.

**Con números.** El aceite hace 10 de daño y el fuego, 15. Sumados darían 25; uno sobre el otro hacen 80.

**Al armarla**
- a) **Todo objeto lleva etiquetas.** Fuego, aceite, monedas, velocidad.
- b) **Los efectos miran etiquetas, no objetos.** Por ejemplo: más daño de fuego contra lo que esté aceitado.
- c) **Algunas combinaciones, sin freno.** Son las que después se cuentan.

**Para pedirla.** «Poné una o dos etiquetas en cada mejora, y que una de cada tres, como mínimo, responda a las etiquetas de las demás. Parte de los efectos multiplica; el resto suma.»

**Un juego que la usa.** *Balatro*: hay comodines que agregan puntos y otros que multiplican los que ya hay. La mezcla decide.

**Cómo se arruina.** Se recorta todo lo que se destaca, hasta que ninguna combinación sorprende.

**Diseño.** Escala: intento. Gancho: autoría. En el ejemplo, la combinación da más de tres veces la suma: tiene que notarse a simple vista. Mezclar sumas y multiplicaciones hace que importe el orden y qué falta conseguir. El jugador la tiene que descubrir: insinuala en el texto, no la anuncies.

**En Godot.** `tags: Array[StringName]` en el `Resource` de cada mejora, y efectos que preguntan por la etiqueta, nunca por otro objeto con nombre propio. Así, un objeto nuevo combina con los viejos sin tocar código.

**Se prueba.** Alguien cuenta su combinación sin que le pregunten. Agregar un objeto no obliga a editar otro.

---

## 7. Contras claras (Hard Counters)

**La regla.** Ninguna ventaja sirve contra todos. Siempre hay quien la anule, y eso obliga a cambiar de plan.

**Con números.** Tres tipos en ronda. El veloz alcanza al que dispara; el que dispara castiga al pesado sin dejarlo llegar; el pesado resiste al veloz. A los tres les toca su momento.

**Al armarla**
- a) **Tres para arrancar.** Una victoria y una derrota por tipo.
- b) **Se reconoce de un vistazo.** Silueta y color dicen quién es, sin un cartel.
- c) **En grupos.** Contra un solo tipo la respuesta ya se sabe; con dos juntos hay que pensar.

**Para pedirla.** «Hacé tres clases de enemigo que se ganen en ronda, con siluetas inconfundibles. Una vez presentadas, aparecen juntas, así un arma sola no alcanza para todo.»

**Un juego que la usa.** *Pokémon*: agua, fuego y planta se ganan en ronda.

**Cómo se arruina.** La contra pesa tanto que el resultado se sabe antes del primer golpe.

**Diseño.** Escala: encuentro. Gancho: dominio. La decisión es "a quién primero, y con qué". Una contra es una ventaja, no un candado: con la herramienta equivocada se gana igual, más caro. Presentá cada tipo solo una vez antes de mezclarlo.

**En Godot.** Una sola tabla tipo contra tipo, en un `Resource`: cambiar un número no toca ningún enemigo. Probá las siluetas en gris y de lejos: si no se distinguen, el color no alcanza.

**Se prueba.** Frente a un grupo mezclado, el jugador cambia de blanco o de arma. Con una sola arma se puede, y cuesta.

---

## 8. Un recurso, dos usos (One Resource, Two Uses)

**La regla.** Una sola reserva paga dos urgencias.

**Con números.** Un tanque a medio llenar y dos salidas: curarse, para aguantar un rato más, o pegar fuerte, para terminar ya. Con lo que hay se paga una.

**Al armarla**
- a) **De dos barras, una.** La vida que se recupera y el golpe especial se llevan bien.
- b) **Justo de menos.** Que alcance para todo tiene que ser la excepción.
- c) **Se carga peleando.** Acertar la llena; quedarse quieto, no.

**Para pedirla.** «Una única barra de energía para la curación y los especiales. La cargan los golpes acertados. Buscá un tope y unos costos con los que normalmente haya que elegir.»

**Un juego que la usa.** *Hollow Knight*: el alma se junta a golpes de aguijón y se va en curarse o en hechizos.

**Cómo se arruina.** Se recarga sola con el paso del tiempo. La mejor jugada pasa a ser esconderse.

**Diseño.** Escala: de momento a encuentro. Gancho: la decisión misma. Agrega profundidad *sacando* una barra. Como se gana pegando, el jugador herido tiene que acercarse: el peligro es también la cura. Usar cualquiera de las dos expone un instante (9 al revés: el aviso es tuyo).

**En Godot.** Un componente dueño de la energía, con su tope. Perillas: tope, ganancia por golpe, costo de curar, costo del especial. Empezá con un tope apenas menor que la suma de los dos costos.

**Se prueba.** En la misma pelea, el jugador a veces cura y a veces ataca. Quedarse quieto no rellena nada.

---

## 9. Peligro avisado (Telegraphed Danger)

**La regla.** Ningún golpe llega sin anuncio. El que lo recibe sabe qué hizo mal, y vuelve.

**Con números.** Un ataque en tres tiempos: **anuncio**, 0,6 s con el arma en alto y una marca de alerta; **golpe**, 0,1 s; **recuperación**, 0,8 s con el arma caída. El primero dice "esquivá"; el último, "pegá".

**Al armarla**
- a) **El anuncio.** Una pose que no se confunde, de alrededor de medio segundo.
- b) **El golpe, corto.** Puede ser rapidísimo: ya se avisó.
- c) **La ventana.** Mientras el enemigo se recompone, le toca al jugador.

**Para pedirla.** «Partí los ataques enemigos en anuncio, golpe y recuperación. El anuncio dura unos 0,6 s y tiene pose y sonido propios; el golpe es breve; en la recuperación se lo puede castigar.»

**Un juego que la usa.** *Punch-Out!!*: los rivales se delatan con un gesto justo antes de la piña.

**Cómo se arruina.** Dos ataques comparten el anuncio cuando el jugador todavía está aprendiendo los dos.

**Diseño.** Escala: momento. Gancho: dominio. Es la base de la justicia: sin esto, ninguna otra mecánica de pelea se siente bien. Leer → esquivar → pegar ya es un loop completo. El momento es la clave: una vez aprendidos los dos ataques, compartir el inicio es una dificultad válida. En un juego de miedo, el aviso puede ser solo sonido, pero tiene que estar.

**En Godot.** Tres estados (`Windup`, `Strike`, `Recover`) con `/add-state-machine`. Perillas: `windup = 0.6`, `strike = 0.1`, `recover = 0.8`. La caja de daño se prende solo en `Strike`. Pose y sonido propios por ataque; la anticipación, en `godot-animation`.

**Se prueba.** Después de un golpe recibido, el jugador puede decir qué vio. Con el sonido apagado se entiende, y mirando a otro lado, también.

---

## 10. El pico de poder (The Power Spike)

**La regla.** Casi todo el tiempo, presa. Por un rato, lo contrario.

**Con números.** Una curva de poder casi plana, que sube apenas, mientras escapa. En el medio, 10 segundos de cazador. Después, otra vez a escapar. El salto parece enorme por lo bajo que viene lo demás.

**Al armarla**
- a) **Que antes pese.** Un tiempo largo perseguido le da valor al cambio.
- b) **Se invierten los papeles.** Lo que perseguía ahora huye.
- c) **Avisa que se termina.** Una cuenta regresiva, antes del final.

**Para pedirla.** «Un poder poco frecuente que dura 10 segundos. Mientras está, nada frena al jugador y los enemigos huyen. La música cambia al entrar, y los 3 segundos finales parpadean.»

**Un juego que la usa.** *Pac-Man*: la pastilla grande da vuelta la persecución.

**Cómo se arruina.** Aparece tan seguido que ser fuerte es lo de todos los días.

**Diseño.** Escala: encuentro. Gancho: alivio. Lo que emociona es el cambio de rol, no el daño. Trae su propia decisión: guardarlo o usarlo ya. Los últimos 3 segundos son otra mecánica escondida: ¿un enemigo más, o buscar refugio? (2). Si el juego quiere miedo sostenido, uno por acto alcanza.

**En Godot.** Un estado `Flee` en los enemigos, que entra con una señal del jugador. Perillas: `spike_duration = 10.0`, `warning_time = 3.0`, y cada cuánto aparece. La luz y la música cambian al entrar, no de a poco.

**Se prueba.** Al activarlo, el jugador cambia de dirección y va hacia los enemigos. Cuando termina, sabía que terminaba.

---

## 11. La remontada (The Comeback)

**La regla.** El que viene atrás recibe una mano, y nadie da la partida por perdida.

**Con números.** En una carrera, la caja de objetos depende del puesto: al último le toca un cohete; al tercero, un turbo; al segundo, un escudo; al que va primero, una banana.

**Al armarla**
- a) **Antes que nada, un número.** Cuánto le falta: metros, puntos o vidas.
- b) **Se regala la ocasión.** Aprovecharla sigue siendo cosa suya.
- c) **Se apaga al acercarse.** Con la carrera pareja ya no hay mano.

**Para pedirla.** «La calidad del objeto depende de la distancia al primero: cuanto más lejos, mejor. Que la ventaja se diluya al recortar, y que ningún objeto alcance por sí solo para ganar.»

**Un juego que la usa.** *Mario Kart* reparte así sus cajas: lo más fuerte para el fondo, la banana para la punta.

**Cómo se arruina.** Se frena a quien va primero sin mostrar por qué. Se lee como trampa del juego.

**Diseño.** Escala: intento. Gancho: esperanza. Es realimentación que corrige: el freno de la 3 y la 6. La ayuda es un objeto que se ve y se juega, no un número escondido. En un juego de una persona, la diferencia se mide contra el propio juego: poca vida, varias muertes en el mismo lugar. Para competir en serio, que se pueda apagar.

**En Godot.** Una `Curve` de diferencia → calidad de la ayuda: `help_curve.sample(gap / max_gap)`, en cero cerca del líder. Con un `@export` se dibuja en el inspector. En red, el sorteo lo hace el host.

**Se prueba.** En partidas entre gente pareja, el que va primero a la mitad no gana siempre. Quien recibió la ayuda y la usó mal, sigue último.

---

## 12. El espacio que se cierra (The Closing Space)

**La regla.** El lugar seguro es cada vez más chico. Tarde o temprano, todos se cruzan.

**Con números.** Una partida de 10 minutos con la zona en tres tamaños. En el minuto 1 sobra mapa y se explora. En el 5 ya hay cruces. En el 10 no queda un rincón. Nadie espera escondido a que los demás se eliminen.

**Al armarla**
- a) **Arranca grande.** Hay un rato para recorrer y juntar.
- b) **Se reduce a saltos, y avisa.** El recorte que viene se muestra con tiempo.
- c) **Termina mínimo.** El cierre es una pelea en una baldosa.

**Para pedirla.** «Una zona segura con cinco reducciones. La siguiente se dibuja en el mapa 30 segundos antes. Afuera se pierde vida, y en cada reducción se pierde más rápido.»

**Un juego que la usa.** *Fortnite*: la tormenta lleva a gente repartida por toda una isla hasta un solo claro.

**Cómo se arruina.** Se cierra tan de golpe que mata la zona, y no el rival.

**Diseño.** Escala: intento. Gancho: tensión. Es convergencia: garantiza un final sin un reloj en pantalla. No hace falta un círculo: la noche que avanza, el agua que sube, el fuego, la luz que se apaga, una criatura que ocupa cuartos. Los pasos dan el descanso (18); un cierre continuo no lo da. También sirve para una sola persona.

**En Godot.** Un arreglo de pasos en un `Resource`: radio, espera, duración, daño. Perillas: 5 pasos, `announce_time = 30.0`. Cada zona nueva cae entera dentro de la anterior y sobre piso que se puede caminar.

**Se prueba.** La mayoría muere por otro jugador (o por un enemigo), no por la zona. El tiempo de partida varía poco.

---

## 13. Estuviste cerca (So Close)

**La regla.** La derrota muestra a qué distancia quedó. Esa distancia es la razón del próximo intento.

**Con números.** La barra del jefe llega al 94 %, con una marca donde cayó y otra en la meta. Faltaba un 6 %: cuesta no probar otra vez.

**Al armarla**
- a) **Una medida de avance.** Metros recorridos, vida del jefe o tiempo aguantado.
- b) **En el momento de perder.** Una barra y una marca; el resto distrae.
- c) **Con su récord al lado.** Superarse ya es una meta.

**Para pedirla.** «Al perder, una única barra con tres datos: hasta dónde llegó ahora, su mejor marca y el final. El botón para volver a intentar va pegado abajo.»

**Un juego que la usa.** *Cuphead*: la pantalla de derrota dibuja cuánto del jefe se recorrió.

**Cómo se arruina.** Se inventa el "casi". Se descubre, y ya no se cree en ninguna barra.

**Diseño.** Escala: intento. Gancho: "casi". Convierte el castigo en una meta concreta. Funciona también con un 30 %, por la marca del mejor intento: hay avance aunque la meta esté lejos. Va siempre con la 14; cómo conviven está en [loops.md](loops.md) §6. Si el juego no tiene interfaz, el "casi" puede estar en el mundo: la puerta a la vista desde donde caíste.

**En Godot.** Una sola fuente de progreso entre 0 y 1, que ya calcula el nivel o el jefe. La interfaz solo la lee. Guardá el mejor intento con la partida.

**Se prueba.** Después de perder, el jugador reintenta sin mirar otra cosa. La barra coincide con lo que pasó.

---

## 14. Reintento al instante (Instant Retry)

**La regla.** Perder cuesta menos de un segundo. Así, lo difícil no cansa.

**Con números.** Un circuito de dos estaciones, jugar y fallar. De la primera a la segunda se aprende algo; de la segunda a la primera se vuelve en menos de 1 segundo, sin un menú en el camino. A vuelta más corta, más vueltas.

**Al armarla**
- a) **Nada en el medio.** Ni menú, ni carga, ni «¿seguro?».
- b) **Al lado de donde falló.** Lo que ya sabe hacer no se repite.
- c) **Siempre idéntico.** El intento nuevo arranca igual que el anterior.

**Para pedirla.** «Morir y volver a moverse tiene que llevar menos de un segundo y un botón. La escena queda cargada: lo que vuelve a su valor inicial son las posiciones y los estados.»

**Un juego que la usa.** *Super Meat Boy*: el personaje reaparece al instante, y por eso se aguantan cientos de muertes.

**Cómo se arruina.** Una muerte larga, con su animación, que no se puede cortar.

**Diseño.** Escala: intento. Gancho: "casi". El loop es fallar → aprender → probar: si fallar no enseña nada (9), reiniciar rápido solo repite la frustración. Cuanto más difícil el juego, más corta la vuelta. Si la muerte tiene que pesar (miedo, historia), cobrala con lo que se pierde y no con segundos de espera.

**En Godot.** Cada cosa que cambia sabe volver a su estado inicial: un grupo `resettable` y `get_tree().call_group(&"resettable", &"reset")`. Entran también los `Timer`, los `Tween`, los proyectiles vivos y la semilla del `rng`. Diseñalo desde el primer corte: agregarlo tarde obliga a tocar todo.

**Se prueba.** Medí desde la muerte hasta poder moverse: menos de 1 segundo. El intento 50 arranca igual que el primero.

---

## 15. La recompensa sorpresa (The Surprise Reward)

**La regla.** Lo habitual es poco; de vez en cuando, muchísimo. La gracia está en no saber cuál toca.

**Con números.** Cinco cofres iguales por fuera. Cuatro traen algo chico; uno, el premio que salva la sesión.

**Al armarla**
- a) **Ninguno vacío.** Abrir y no encontrar nada solo fastidia.
- b) **El enorme, raro.** Alrededor de 1 de cada 20 para arrancar.
- c) **Un momento de suspenso.** Unos 2 segundos entre abrir y ver.

**Para pedirla.** «Cofres con premio chico casi siempre y uno enorme en un 5 % de los casos. El enorme sale, a más tardar, en el cofre 30. Al abrir hay una revelación breve.»

**Un juego que la usa.** *Vampire Survivors*: hay cofres con una mejora, con tres y con cinco.

**Cómo se arruina.** Se cobra plata de verdad por la sorpresa. Eso ya es apostar con dinero.

**Diseño.** Escala: de encuentro a juego. Gancho: curiosidad. La garantía evita la mala racha: con 5 %, cerca del 23 % de las veces se llega al cofre 30 sin premio. Con la garantía, el premio sale en promedio cada 16 cofres. La sorpresa va en los premios, nunca en el daño (9). Si el cofre se abre muy seguido, que la revelación se pueda saltear.

**En Godot.** Un contador de cofres sin premio, guardado con la partida, y el `rng` de la partida. Perillas: `jackpot_chance = 0.05`, `pity_after = 30`, `reveal_time = 2.0`. En red, sortea el host.

**Se prueba.** Un test que abre miles de cofres: la tasa da lo esperado y nunca pasa del tope. Jugando, nadie dice "¿esto nomás?" ante el chico.

---

## 16. Corré contra tu fantasma (Race Your Ghost)

**La regla.** El rival es uno mismo, en su mejor día: ni muy bueno ni muy malo.

**Con números.** En la pista corren dos: la mejor vuelta anterior, transparente, y la de ahora, 0,4 s adelante.

**Al armarla**
- a) **Guardar la mejor.** Posición y rotación, con su tiempo.
- b) **Un fantasma que no molesta.** Se ve a través de él y no choca.
- c) **La diferencia, todo el tiempo.** Un solo número: +0,4 s.

**Para pedirla.** «Registrá la mejor vuelta con 20 muestras por segundo de posición y rotación, y mostrala en la siguiente como una figura translúcida que no choca con nada. En pantalla, los segundos de ventaja o de atraso.»

**Un juego que la usa.** *Trackmania*: se vuelve a largar decenas de veces por unas centésimas contra un fantasma.

**Cómo se arruina.** El único fantasma es el del récord del mundo. A casi todos les queda lejísimos.

**Diseño.** Escala: intento. Gancho: dominio. Dificultad que se ajusta sola, sin tocar un número. Con la 14 forma el loop más barato que hay: un nivel solo rinde horas. Si querés rivales, ofrecé el que está apenas arriba. Fuera de las carreras: el rastro del intento anterior, o dónde caíste.

**En Godot.** Muestras a 20 Hz con su tiempo, e interpolá entre dos (`Transform3D.interpolate_with()`, o `lerp` y `lerp_angle` en 2D): sin eso, va a tirones. La diferencia es de *tiempo* en el mismo punto del recorrido, no de distancia: hace falta un progreso, por puntos de control o con `Curve3D.get_closest_offset()`. El fantasma es solo la parte visual, sin cuerpo.

**Se prueba.** El fantasma llega en el mismo tiempo que el intento grabado. El jugador reinicia apenas ve que va perdiendo.

---

## 17. El atajo oculto (The Hidden Shortcut)

**La regla.** Hay un camino mejor, y nadie lo dice. El que lo descubre siente que le ganó de mano a quien hizo el nivel.

**Con números.** Una ruta que sube, baja y rodea, a la vista de todos, y un hueco que la corta en diagonal. Los dos salen y llegan al mismo lugar.

**Al armarla**
- a) **Una pista, y chica.** Una moneda fuera de lugar, una pared agrietada, un hueco.
- b) **Verlo no alcanza.** Además hay que saber cruzarlo.
- c) **Que rinda.** Si ahorra poco, nadie se lo cuenta a otro.

**Para pedirla.** «Un camino secreto por nivel, sugerido con un detalle visual. Cruzarlo exige destreza, y recorta entre un 10 y un 15 % del tiempo.»

**Un juego que la usa.** *Super Mario Bros.*: quien camina por encima del techo llega a las tuberías que saltean mundos.

**Cómo se arruina.** Está tan escondido que no lo descubre ninguno: es trabajo perdido.

**Diseño.** Escala: intento. Gancho: curiosidad. Da motivo para volver a un nivel ya ganado, sobre todo junto con la 16. La pista usa el idioma del juego: si las grietas se rompen en un lado, se rompen en todos. Encontrar uno enseña a buscar los demás: que el primero sea fácil.

**En Godot.** Medí las dos rutas con el mismo personaje: `shortcut_saving` entre 0,10 y 0,15. La pista tiene que verse desde el camino normal: captura desde ahí. Que el atajo no saltee un guardado ni un disparador que el nivel necesita.

**Se prueba.** De varias personas, alguna lo encuentra sin ayuda. Quien lo encuentra lo cuenta.

---

## 18. Tensión y descanso (Tension and Release)

**La regla.** Lo intenso se mide contra la calma de al lado. Sin pausas, todo es parejo.

**Con números.** La tensión de un nivel, dibujada: una pelea, un respiro, otra más brava, otro respiro y el jefe. Tres subidas, y la última es la más alta.

**Al armarla**
- a) **Primero, el dibujo.** La curva se decide antes que las paredes.
- b) **Pausas de verdad.** Nadie ataca, la música baja y hay algo lindo para mirar.
- c) **De menor a mayor.** Una subida que no supera a la que pasó se siente como un bajón.

**Para pedirla.** «Ritmo de nivel con subidas y pausas. Tras una pelea grande, de 20 a 30 segundos sin enemigos y con la música baja. La dificultad crece de una subida a la otra.»

**Un juego que la usa.** *Left 4 Dead*: un director invisible mide la presión, la hace subir y después la corta un rato.

**Cómo se arruina.** Acción sin cortes. En cinco minutos ya nadie la registra.

**Diseño.** Escala: intento. Gancho: alivio. Ordena a todas las demás: decide *cuándo* va cada una. El descanso es donde se elige (5), se explora (17), se ve lo inalcanzable (19). En un juego de miedo, el descanso también asusta, si el jugador aprendió que después viene algo; pero alguno tiene que ser de verdad.

**En Godot.** Dos formas. A mano: zonas (`Area3D` o `Area2D`) que prenden y apagan picos. Con un director: un número de tensión que sube con el daño y los enemigos cerca, y al pasar un tope corta las apariciones de 20 a 30 segundos. Dibujá la curva en el `F<n>` antes de construir.

**Se prueba.** Grabá la tensión de una partida y comparala con la curva dibujada. En el respiro, el jugador suelta el control o mira alrededor.

---

## 19. Herramientas que abren el mundo (Tools That Open the World)

**La regla.** Primero se ve adónde no se llega. Horas después aparece con qué.

**Con números.** En la hora 1, un muro demasiado alto con algo arriba. En la hora 3, un gancho para trepar. El muro es el mismo; el que ahora puede es el jugador.

**Al armarla**
- a) **Verlo temprano.** Sin el recuerdo no hay promesa.
- b) **Herramienta, no llave.** Da gusto usarla también lejos de esa puerta.
- c) **El regreso, pronto.** El camino vuelve a cruzar ese lugar apenas la consigue.

**Para pedirla.** «Tres lugares a la vista y fuera de alcance. Más adelante, una sola herramienta de movimiento permite llegar a los tres, y además sirve para jugar en cualquier parte.»

**Un juego que la usa.** *Metroid*: con la Morph Ball, Samus se hace una bola y entra por conductos que antes eran decorado.

**Cómo se arruina.** Abre una puerta y queda olvidada en el inventario.

**Diseño.** Escala: juego. Gancho: curiosidad. Es el loop más largo: ver → recordar → conseguir → volver. Reutiliza el mapa, así que el contenido rinde el doble. El lugar trabado tiene que *verse* distinto de un decorado y prometer algo. Regla de la herramienta: un verbo nuevo (trepar, encoger, colgarse) y al menos un uso en pelea o en movimiento.

**En Godot.** La herramienta es un componente o un estado que se agrega al personaje, no un `if has_hook` en cada puerta: el muro es solo un muro alto. El mapa de zonas y qué las abre, como un grafo: sirve para comprobar que nadie queda encerrado.

**Se prueba.** Al conseguirla, el jugador nombra un lugar al que quiere volver. La usa en los primeros minutos sin que se lo pidan.

---

## 20. Sistemas que chocan (Systems That Collide)

**La regla.** Pocas reglas, y que se toquen. El resto lo inventa el que juega.

**Con números.** Cuatro piezas: fuego, pasto, viento y jugador. El **fuego** consume el **pasto**, el pasto oculta al **jugador**, el jugador planea con el **viento** y el viento lleva el fuego. Con esas cuatro ya hay una docena de situaciones.

**Al armarla**
- a) **Leyes, no casos.** Si el fuego consume el pasto, lo hace en todo el juego, sin excepciones.
- b) **Nada suelto.** Lo que se agrega afecta a dos cosas que ya estaban, o a más.
- c) **Los trucos se quedan.** Si divierte y no arruina a nadie, no es un error.

**Para pedirla.** «Leyes que valgan para todo, jugador y enemigos incluidos: el fuego prende el pasto, el viento lo lleva más lejos y el agua lo apaga.»

**Un juego que la usa.** *Breath of the Wild*: un pasto prendido genera una corriente que levanta la paravela.

**Cómo se arruina.** Se anula toda salida que no sea la prevista.

**Diseño.** Escala: todas. Gancho: autoría. Es la que más juego da por regla escrita, y la más difícil de probar. Empezá con tres o cuatro elementos y dibujá las flechas: lo que no toca a otras dos cosas, sobra. La regla vale para el jugador también: si el fuego no lo quema, no es una regla. A diferencia de la 6, acá se combinan cosas del *mundo*, no de tu lista de mejoras.

**En Godot.** Un componente por propiedad (`Flammable`, `Wettable`) que se agrega a cualquier escena, y una tabla de reacciones en un `Resource`: qué más qué da qué. Nunca un `if` por par de objetos. Poné topes a lo que se propaga: celdas por segundo, focos a la vez.

**Se prueba.** Alguien resuelve algo de una forma que no planeaste, y el juego lo acepta. Un objeto nuevo con `Flammable` se quema sin una línea más.
