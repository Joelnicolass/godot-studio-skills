---
name: godot-game-design
description: >-
  Diseña mecánicas, loops y ganchos (hooks) que hacen divertido un juego: 20 mecánicas probadas
  (riesgo y recompensa, combo, timing perfecto, elegir una de tres, sinergia, contras, ataque
  avisado, reintento al instante, tensión y descanso, atajo oculto, sistemas que chocan…) con sus
  números de arranque, su error común y cómo se arman en Godot. Usar al definir el core loop, el
  loop central de un PRD o un GDD, el ritmo, la dificultad, la progresión, las recompensas o el
  castigo por perder; cuando algo funciona pero aburre, se siente injusto o nadie vuelve a jugar; o
  al preguntar "¿qué mecánica le sumo?". No es el feel (godot-juicy) ni investigar otro juego
  (godot-feature-research).
---

# Godot — diseñar mecánicas, loops y ganchos

Tres archivos. Leé el que haga falta:

| Archivo | Qué trae | Cuándo |
|---|---|---|
| Este | Vocabulario, las 20 de un vistazo, qué usar según el síntoma, reglas comunes | Siempre |
| [mechanics.md](mechanics.md) | Las 20 completas: la regla, un ejemplo con números, cómo armarla, un pedido listo para la IA, un juego que la usa, cómo se arruina, y cómo diseñarla y probarla en Godot | **Antes de proponer o implementar una.** Leé su ficha entera |
| [loops.md](loops.md) | Anatomía de un loop, loops por escala, tipos de gancho, realimentación, recetas de varias mecánicas, choques entre ellas, qué kit ayuda | Al diseñar el loop central, o al juntar dos o más mecánicas |

Las 20 mecánicas, sus números y sus juegos de referencia salen de la serie «Game Mechanics That Make Games Fun», de **@Aiazujeta**; el texto es de este kit. El vocabulario, los síntomas, `loops.md` y los bloques «Diseño», «En Godot» y «Se prueba» son un agregado.

## 1. Vocabulario

| Concepto | Qué es | Dónde se ve más claro |
|---|---|---|
| **Mecánica** | Una regla que el jugador puede usar o sufrir. Se dice con un verbo: guardar, esquivar, elegir | Todas |
| **Loop** | Lo que se repite: señal → decisión → acción → respuesta → premio o castigo → motivo para otra vuelta | 3, 8, 14 |
| **Loop central** | El que se repite más veces por partida. Si ese no divierte solo, nada de lo de arriba lo salva | 3, 4, 9 |
| **Gancho (hook)** | El motivo para *otra* vuelta: codicia, "casi", curiosidad, dominio, autoría, alivio | 2, 13, 16, 19 |
| **Decisión** | Dos opciones buenas y algo que se pierde al elegir. Si una siempre gana, no hay decisión | 1, 2, 5, 8 |
| **Apuesta** | Lo que el jugador puede perder ahora mismo. Sin apuesta no hay tensión | 2, 12 |
| **Legibilidad** | El jugador ve el peligro, la contra o el premio *antes* de actuar | 1, 4, 7, 9 |
| **Justicia percibida** | Al perder, se culpa a sí mismo y no al juego | 9, 11, 13 |
| **Dominio (mastery)** | El mismo contenido rinde más porque el jugador mejoró | 4, 16, 17 |
| **Progresión** | Cambia el jugador o su personaje, y el mundo viejo se ve distinto | 5, 6, 19 |
| **Autoría** | Cada partida es de quien la jugó | 5, 6, 20 |
| **Emergencia** | Reglas simples que se cruzan y dan jugadas que nadie planeó | 6, 20 |
| **Ritmo (pacing)** | Picos y descansos. Sin descanso, nada se siente intenso | 10, 18 |
| **Realimentación** | Ganar ayuda a ganar (amplifica) o perder ayuda a volver (corrige) | 3 y 6; 11 |
| **Escasez** | No alcanza para todo, y por eso importa en qué se gasta | 8 |
| **Convergencia** | Algo obliga a que la partida termine | 12 |

## 2. En qué orden diseñar

1. **Leé lo que ya está decidido**: `PRD.md` o el GDD, `FEATURES.md`, `VISUAL.md`. La fantasía y los no-goals mandan sobre cualquier mecánica de esta lista.
2. **Escribí el loop central en una línea** con verbos: "me acerco → espero el aviso → esquivo → pego en la recuperación → gano energía → decido si curo o ataco".
3. **Buscá el paso flojo** con la tabla de síntomas (§4) o la anatomía de [loops.md](loops.md).
4. **Proponé dos o tres mecánicas, no veinte.** De cada una: qué paso del loop arregla, qué decisión nueva le da al jugador, qué se saca o se simplifica a cambio, y con qué choca. Decí cuál recomendás. **Elige el usuario.**
5. **Una por vez** al código, con su escena de prueba. Dos mecánicas nuevas juntas no dejan saber cuál funcionó.
6. **Los números de las fichas son de arranque**, no verdades: van a `@export` o a su `.tres`, con su fila en `docs/tuning.md`, y se ajustan jugando.
7. **Probala como la ficha dice** («Se prueba»). Si no cambió lo que el jugador hace, sacala.

## 3. Las 20 de un vistazo

Escala: **momento** (hasta unos segundos), **encuentro** (hasta unos minutos), **intento** (un nivel, una run, una partida), **juego** (horas).

| # | Mecánica | La regla | Escala | Gancho |
|---|---|---|---|---|
| 1 | Riesgo y recompensa | Lo peligroso paga más que lo seguro | Encuentro | Codicia |
| 2 | Tentar a la suerte | Guardá lo que tenés, o apostalo todo a un paso más | Momento → encuentro | Codicia |
| 3 | El medidor de combo | Un reloj baja y cada golpe lo rellena | Momento | Impulso |
| 4 | Timing perfecto | El mismo botón vale mucho más en el instante justo | Momento | Dominio |
| 5 | Elegir una de tres | Tres mejoras buenas; te quedás con una | Intento | Autoría |
| 6 | Sinergia | Dos cosas débiles juntas son una barbaridad | Intento | Autoría |
| 7 | Contras claras | Todo lo fuerte es débil ante algo | Encuentro | Dominio |
| 8 | Un recurso, dos usos | Lo mismo paga dos cosas que necesitás mucho | Momento → encuentro | Decisión |
| 9 | Peligro avisado | Todo ataque se anuncia | Momento | Dominio |
| 10 | El pico de poder | Débil casi siempre, imparable unos segundos | Encuentro | Alivio |
| 11 | La remontada | Se ayuda a quien va perdiendo | Intento | Esperanza |
| 12 | El espacio que se cierra | La zona segura se achica | Intento | Tensión |
| 13 | Estuviste cerca | Al perder, mostrá cuánto faltaba | Intento | "Casi" |
| 14 | Reintento al instante | De vuelta en el juego en menos de un segundo | Intento | "Casi" |
| 15 | La recompensa sorpresa | Casi todas chicas, unas pocas enormes | Encuentro → juego | Curiosidad |
| 16 | Corré contra tu fantasma | El rival es tu mejor intento | Intento | Dominio |
| 17 | El atajo oculto | Un camino más rápido, solo para curiosos | Intento | Curiosidad |
| 18 | Tensión y descanso | Después de cada momento intenso, uno tranquilo | Intento | Alivio |
| 19 | Herramientas que abren el mundo | Mostrá un lugar inalcanzable; más tarde, da con qué llegar | Juego | Curiosidad |
| 20 | Sistemas que chocan | Reglas simples que se afectan entre sí | Todas | Autoría |

## 4. Según el síntoma

| Lo que pasa | Probá | Por qué |
|---|---|---|
| Pelear es apretar el mismo botón | 4, 7, 9 | Hay que mirar y elegir, no repetir |
| El jugador se esconde y espera | 3, 8, 12 | Avanzar paga; esperar cuesta |
| Todos juegan igual | 5, 6, 20 | La partida depende de lo que eligió cada uno |
| "Me mató de la nada" | 9; 1c y 4 (la señal a la vista) | La pérdida pasa a ser culpa propia. Cómo se tiene que ver el aviso: [receta 10](../godot-vfx-direction/recipes.md#10-un-ataque-que-se-lee) |
| Pierden y cierran el juego | 13, 14; 11 si hay rivales | Vuelven antes de enojarse, con algo cerca |
| Ya saben que ganaron o perdieron a mitad de partida | 11, 12 | Siempre hay una chance y siempre hay un final |
| Los golpes no se sienten: el enemigo ni se entera | Ninguna: la regla está bien | Falta quien lo reciba: [godot-impact-direction](../godot-impact-direction/SKILL.md) |
| Todo es intenso y nada impacta | 18, 10 | El pico se siente por lo bajo que es el resto |
| Las recompensas dan igual | 15, 5, 1 | Que cambien lo que se hace, no solo un número |
| Los recursos sobran | 8, 2 | Dos usos, o algo que perder |
| El mundo se recorre una vez y listo | 17, 19, 16 | Motivos para volver al mismo lugar |
| Hace falta contenido nuevo todo el tiempo | 20, 6, 16 | Las reglas y el jugador producen variedad |
| Las partidas no terminan nunca | 12 | El mapa las cierra |

## 5. Lo que las 20 tienen en común

- **Primero se ve, después se paga.** El riesgo (1), la señal (4), la contra (7), el golpe (9), la próxima zona (12), la pista (17), el lugar trabado (19): todo se muestra antes.
- **El camino normal siempre funciona.** La ruta segura llega (1), el timing común pega (4), un cofre nunca está vacío (15). Lo especial es un extra.
- **Tiene que doler o faltar.** Se pierde el pozo entero (2), nunca alcanza para las dos cosas (8), las otras dos mejoras se van (5).
- **Se gana jugando, no esperando.** El combo (3) y la energía (8) suben al pegar.
- **Lo raro queda raro.** El pico de poder (10) y el premio enorme (15) valen porque casi nunca están.
- **Se festeja.** Destello, sonido propio, música que cambia (3, 4, 10, 15). Con `/add-juicy`, o con [godot-vfx-direction](../godot-vfx-direction/SKILL.md) si es un momento entero (un pico de poder, el aviso de un golpe).
- **Reglas, no casos.** Etiquetas y reglas generales (6, 20), nunca un `if` por cada par de objetos.
- **No se le miente al jugador.** Nada de "casi" falsos (13), frenar en secreto al que va ganando (11) ni vender la sorpresa por plata (15). Se nota, y dejan de confiar.

## 6. En el flujo del estudio

- **`/create-prd`**: el loop central y los ganchos salen de acá. Una línea por escala, con la plantilla de [loops.md](loops.md) §8.
- **`/implement-feature`**: el `F<n>` nombra la mecánica, su decisión y su criterio de «Se prueba». El prompt del tech lead y el del developer llevan la ruta absoluta de [mechanics.md](mechanics.md) y el número de ficha: un subagente no ve este chat.
- **`/research-feature`** ([godot-feature-research](../godot-feature-research/SKILL.md)): si el usuario dice "como en Sekiro", la ficha 4 da la forma y la investigación da los números de ese juego.
- **Antes de escribirla a mano**, mirá [godot-kits](../godot-kits/SKILL.md). Qué kit ayuda a cada mecánica: [loops.md](loops.md) §7.

## 7. Qué no hacer

- Sumar mecánicas para tapar un loop central que no divierte. Arreglá ese primero.
- Proponer una sin decir qué decisión agrega y con qué choca ([loops.md](loops.md) §6).
- Copiar los números de una ficha y darlos por buenos sin jugar.
- Meter una que rompe la fantasía: un medidor de combo en un juego de miedo donde el jugador tiene que sentirse indefenso.
- Pegar el pedido de una ficha tal cual y saltear el árbol de archivos y el OK del usuario.
