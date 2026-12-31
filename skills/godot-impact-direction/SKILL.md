---
name: godot-impact-direction
description: >-
  Que un golpe se sienta en el cuerpo: el enemigo no se entera, no hay peso ni impacto, el arma lo
  atraviesa. Dirige el instante del golpe: qué hacen en ese cuadro la luz, el cuerpo que lo recibe,
  la cámara, las manos y el tiempo, con tiempos medidos cuadro por cuadro en tres juegos y código 3D
  para copiar (reacción del cuerpo encima de cualquier animación, estallido que recorta al enemigo a
  contraluz, cámara que se va con el golpe, bordes de pantalla que se corren). Usar para combate
  cuerpo a cuerpo, un parry, una herida, un disparo de cerca, quemar a alguien con luz, hit reaction,
  hit stop, hit feel, "como en Silent Hill 2", "como en The Last of Us" o "como la linterna de Alan
  Wake 2". Dirigir el momento entero (una muerte, una captura, un poder, el aviso de un ataque) es
  godot-vfx-direction; sacudidas y partículas sueltas, godot-juicy.
---

# Godot — dirigir un golpe

Un golpe convence cuando **cinco cosas lo acusan en el mismo cuadro**, y después cada una vuelve a su ritmo: quien lo recibe, la cámara, el tiempo, las manos y la luz. Si falta quien lo recibe no hay golpe, por más chispas que haya.

| Archivo | Cuándo |
|---|---|
| Este | Siempre: la idea, las reglas, el método |
| [recipes.md](recipes.md) | Al armarlo: cada parte, sus números de arranque y cómo se arruina |
| [discarded.md](discarded.md) | **Antes de proponer algo**: lo que ya se probó y no anduvo, y qué fue en su lugar |
| [code/](code/) | Para copiar al juego, 3D: [hit_recoil.gd](code/hit_recoil.gd), [hit_camera.gd](code/hit_camera.gd), [hit_burst.gd](code/hit_burst.gd) con [sus](code/hit_burst_front.gdshader) [shaders](code/hit_burst_behind.gdshader), [struck_screen.gdshader](code/struck_screen.gdshader) |

Esta skill es el segundo acto de [godot-vfx-direction](../godot-vfx-direction/SKILL.md) (anticipar, **pegar**, resolver), en detalle y para un cuerpo que recibe.

Se jugó en primera persona. En tercera, o con dos personas en la misma pantalla, leé también la [receta 8](recipes.md#8-en-tercera-persona-o-con-dos-en-la-pantalla): cambian los pies, la pausa y la cámara. En 2D valen la idea y las reglas, no el código.

## 1. La idea

Tres juegos en tercera persona, mirados de a un treintavo de segundo. Los ángulos están estimados a ojo (±3°).

| | Silent Hill 2 (2024), cuerpo a cuerpo | The Last of Us 2, cuerpo a cuerpo | Alan Wake 2, la linterna a fondo |
|---|---|---|---|
| Contacto | El arma queda pegada 1 o 2 cuadros | Los dos cuerpos trabados 0,1 a 0,2 s | Un chorro blanco quemado sale del punto exacto, de 0,7 a 1 s |
| Quien lo recibe | Se dobla y gira en 0,1 s; sigue doblado 0,4 a 0,5 s | Sale despedido casi 1 m en 0,1 s, y queda doblado | Queda en silueta negra contra su propio estallido |
| Cámara | Se inclina 8 a 15° **con** el golpe, en 0,15 s, y vuelve lento | Gira 10 a 15° con el golpe y se inclina unos 6° | Se inclina 4 a 5° y vuelve en 0,6 s |
| Lo demás | Nada | Nada | Se oscurece todo; los bordes se corren en radio |

Coinciden en dos cosas que casi siempre se hacen mal:

- **El cuerpo no rebota.** Se va, **se queda** y se rearma despacio. Un resorte se lee como goma.
- **La cámara no vibra: acompaña.** Va para donde fue el golpe y vuelve de a poco. La vibración es un condimento.

Y difieren en una: **la luz es del que pega con luz.** Un caño o un puño convencen sin un solo destello; el estallido, los bordes y la oscuridad son para algo que quema, o para un poder.

## 2. Reglas

1. **Todo en el cuadro 0.** Las partes que lleve ese golpe cambian en el mismo cuadro. Una que llega dos cuadros tarde es otro efecto.
2. **El cuerpo manda.** Se arma primero y solo. Si con la luz y la cámara apagadas no se entiende dónde le pegaron, falta cuerpo.
3. **Se va, se queda, vuelve.** Medio segundo después sigue doblado. Al volver no se pasa.
4. **La cámara va para el lado del golpe**, y no se mete con la puntería.
5. **La luz va detrás del cuerpo y lo recorta.** Puesta en la herida es una mancha que tapa justo lo que hay que ver.
6. **Lo demás baja.** El brillo del propio enemigo a un 15 % mientras dura. Lo blanco pega por lo oscuro que quedó el resto.
7. **Cada golpe de una serie pega más que el anterior:** `strength` 0,5 en el primero, 1 en el último.
8. **Entero, solo para golpes que se cuentan con los dedos.** Uno que se tira todo el tiempo, como un jab, va siempre con `strength` 0, aunque venga en serie: quedan el cuerpo, un empujón de cámara y unas chispas.
9. **El juego decide, esto escucha.** El juego emite el golpe con su daño; el efecto no lo demora, no le saca el control a nadie y no se come un clic.
10. **No le hace mal a nadie.** El tope de destellos por segundo y las opciones para bajarlos son la regla 10 de [godot-vfx-direction](../godot-vfx-direction/SKILL.md). Con todo apagado, el cuerpo solo alcanza para entender el golpe.

## 3. El método

1. **Un video al lado.** Elegí el golpe que querés lograr y miralo cuadro por cuadro. Escribí qué pasa en cada uno antes de tocar un número.
2. **La ficha** de [godot-vfx-direction](../godot-vfx-direction/SKILL.md) (§3), con el «Pega» abierto en las cinco partes: cuáles lleva este golpe y cuáles no. Con ella, el árbol de archivos (`[+]` / `[~]` / `[-]`) y el OK de quien dirige el juego.
3. **Armá en este orden**, y pará cuando sumar una parte ya no cambie lo que se siente: cuerpo, cámara, tiempo, manos, y la luz con sus bordes.
4. **Una hoja de capturas** del golpe propio en los cuadros −1, 0, 1, 2, 3, 5, 8, 13, 24 y 34 (a 60 por segundo), del mismo tamaño que la referencia.
5. **Números además de fotos**, en cada uno de esos cuadros: apertura de la lente, corrimiento, inclinación, y centímetros de cabeza y pecho. El giro se mide por el eje que va de hombro a hombro, no por el frente: con el cuerpo doblado el frente apunta al piso, y el número miente.
6. **En todos los enemigos, de cerca y de lejos.** Lo que anda a 1 m puede no verse a 4.
7. **Con el tiempo frenado de verdad**, no solo a velocidad normal: ahí se rompe la mitad de los golpes ([El tiempo](recipes.md#3-el-tiempo)).
8. **Jugando, con mouse y teclas de verdad.** Contá cuántos clics contestó: un golpe lindo que se come la entrada es peor que uno soso.
9. **El primero, en frío.** Un estallido que nunca se dibujó traba: a la lista de [WarmupKit](../godot-warmup-kit/SKILL.md).

## 4. Según lo que te digan

| Dicen | Suele ser | Probá |
|---|---|---|
| «El enemigo no se entera» | El cuerpo se mueve menos de 10 cm, o tarda | Medí el pecho cuadro por cuadro: de 30 a 45 cm en una décima, unos 15 si es un jab. Si da 0, mirá los nombres de los huesos |
| «No hay efecto de cámara» | Se gastó en el cuadro en que se frenó el tiempo, o alguien pisa la lente | [El tiempo](recipes.md#3-el-tiempo); [La cámara](recipes.md#2-la-cámara) |
| «Es una mancha blanca» | El estallido en la herida, o mucha energía | Llevarlo detrás del cuerpo y bajar la energía |
| «Gira como un trompo» | Giro en el eje vertical, o una animación de zarpazo que lo trae | `turns` en 0. En un ataque suyo, girá el cuerpo lo contrario que el pecho |
| «Parece de goma» | Vuelve con un resorte | Que se quede doblado y vuelva sin pasarse |
| «Patina», «flota» | En tercera persona se ven los pies | [Receta 8](recipes.md#8-en-tercera-persona-o-con-dos-en-la-pantalla) |
| «El segundo golpe no hace nada» | Llega con el cuerpo todavía doblado | Menos `strength`: el que pega poco vuelve antes |
| «De lejos no se ve» | Medidas en metros, o las manos lo tapan | Tamaño según la distancia; las manos por abajo |
| «Marea», «cansa» | La cámara entera en cada golpe chico | Regla 8, y `amount` de `HitCamera` en las opciones |

## 5. Listo cuando

- En el cuadro 0 cambiaron todas las partes de la ficha, y se puede señalar cada una en la hoja.
- En el cuadro 5 (a 60 por segundo) el cuerpo se lee entero; si hay estallido, en negro contra la luz.
- Uno fuerte sigue doblado a los 0,4 s y a los dos segundos está de vuelta, sin nada en el aire. Uno que se repite volvió antes del siguiente.
- Los números dan lo mismo con el tiempo frenado que a velocidad normal.
- Quien juega no perdió un clic, y la puntería cayó donde apuntaba.
- El costo está medido en el peor caso, con el enemigo encima.

## 6. Con las otras skills

| Pregunta | Quién contesta |
|---|---|
| ¿Qué pasa en el instante en que un golpe toca un cuerpo? | Esta |
| ¿Cómo se siente el momento entero: el aviso, el final, lo que queda? | [godot-vfx-direction](../godot-vfx-direction/SKILL.md) |
| ¿Cómo hago una sacudida, un freno, una tanda de chispas? | [godot-juicy](../godot-juicy/SKILL.md): las piezas sueltas |
| ¿Cómo se anima el ataque, o una reacción hecha a mano? | [godot-animation](../godot-animation/SKILL.md) |
| ¿Cuánto daño, qué ventana tiene el parry, es justo? | [godot-game-design](../godot-game-design/SKILL.md) |

El tajo que se ve en el aire es StrokeKit; la sangre, SpillKit; un cuerpo que queda ardiendo, FireKit; una parte blanda que tiembla, JiggleKit ([godot-kits](../godot-kits/SKILL.md)).

En red cada máquina dibuja el suyo cuando le llega el golpe, y el tiempo no se frena para todos ([El tiempo](recipes.md#3-el-tiempo)).

## 7. De dónde sale

De un juego de terror en primera persona, 3D, Forward+, de noche, con nueve enemigos y cámara lenta en el golpe: ahí se jugaron las partes, los números y los descartes. En una notebook de 2024, con el enemigo encima, todo junto sumó unos 3 ms por cuadro mientras dura. La tabla de §1 sale de mirar videos públicos: [Silent Hill 2](https://www.youtube.com/watch?v=kQaMSxE1Fwc), [The Last of Us 2](https://www.youtube.com/watch?v=aRjSiwbZVLw) y [Alan Wake 2](https://www.youtube.com/watch?v=TKS-Hk5LWYc).

El código se rehízo para que sirva en cualquier juego y se probó en un proyecto vacío, con un esqueleto de cajas, en Forward+ y en Compatibility: a velocidad normal, frenando el tiempo en el mismo cuadro del golpe, con el tiempo parado, de frente, de costado y por la espalda, y tres golpes en un segundo. Para un juego de peleas en tercera persona se probó midiendo, sin verlo: de ahí sale la receta 8.

Sin jugar: tercera persona, un golpe por la espalda, dos en la misma pantalla, un juego claro, la web, un teléfono y el sonido.
