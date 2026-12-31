# Recetas

Los números son de arranque, para algo del tamaño de una persona visto a 1 a 4 metros: van en `@export` y se ajustan jugando. Todo el código es 3D y corre en segundos de verdad.

Los tres nodos reciben lo mismo:

- **`way`: para dónde va el golpe, en el mundo.** Del que pega al que recibe, más el lado al que va el brazo: `(target - attacker).normalized() + camera.global_basis.x * side`. El largo no importa. Con eso cada uno se arregla solo, sea de frente, de costado o por la espalda.
- **`strength`, de 0 a 1.** 0 es el que se tira todo el tiempo; una serie de golpes fuertes va de 0,5 a 1.

1. [Quien lo recibe](#1-quien-lo-recibe) · 2. [La cámara](#2-la-cámara) · 3. [El tiempo](#3-el-tiempo) · 4. [Las manos](#4-las-manos) · 5. [La luz](#5-la-luz) · 6. [Los bordes de la pantalla](#6-los-bordes-de-la-pantalla) · 7. [Todo junto](#7-todo-junto) · 8. [En tercera persona, o con dos en la pantalla](#8-en-tercera-persona-o-con-dos-en-la-pantalla)

**Qué lleva cada golpe:**

| | Cuerpo | Cámara | Tiempo | Manos | Luz y bordes |
|---|---|---|---|---|---|
| Uno fuerte, con un arma o un puño | Sí | Sí. Sin luz que ayude puede más: hasta 15° en el segundo número de `leans` | Sí | En primera persona | No |
| Quemar con luz, un poder | Sí | Sí | Sí | En primera persona | Sí |
| Uno que se tira todo el tiempo | `strength` 0: unos 15 cm, y vuelve antes del siguiente | `strength` 0: apenas | No | Un empujón | No: unas chispas o polvo de [godot-juicy](../godot-juicy/SKILL.md) |

## 1. Quien lo recibe

[hit_recoil.gd](code/hit_recoil.gd): un `SkeletonModifier3D`, hijo del `Skeleton3D`. Va encima de cualquier pose, así que sirve en medio de un ataque o de un salto.

Uno fuerte (`strength` 1), contando desde el contacto:

| Tramo | Hasta | Qué hace |
|---|---|---|
| Pegado | 0,045 s | Apenas se mueve: el arma todavía está adentro |
| Sale | 0,13 s | Doblado sobre la herida; el pecho, unos 45 cm para atrás |
| **Se queda** | 0,42 s | Doblado. Es lo que hace que se lea |
| Se rearma | 1,5 s | Despacio, sin pasarse. Al segundo le faltan unos 7 cm |

Con `strength` 0 mueve el pecho unos 15 cm y a los 0,3 s ya volvió: así el golpe siguiente también se ve.

- La cabeza y los brazos llegan después y se pasan una sola vez, como un látigo.
- **Los huesos** se llaman distinto en cada modelo: `chest`, `heads` y `arms` van en el inspector. Uno que no existe se saltea sin avisar: si no se dobla, mirá los nombres primero.
- **De frente a la cámara no gira sobre su eje.** Visto de costado, girar 90° es un golpe; en primera persona, un trompo. Por eso `turns` arranca en 0: subilo solo con la cámara al costado.
- **Si ya venía doblado, el golpe lo endereza.** Doblarlo más lo da vuelta (`already_bent`).
- **Por la espalda** se va para adelante y se arquea en vez de doblarse, la mitad (`arches`).
- **Es solo lo que se ve.** Vuelve a su lugar, y el collider no se mueve. Si el golpe empuja de verdad, eso lo hace el juego, y `moves_m` baja otro tanto.
- **Entre golpe y golpe no se recupera del todo:** un temblor chico que crece con el daño dice cuánto falta. Es de la animación del enemigo, no de esta pieza.

**Se arruina** con una animación de golpe que reemplaza a la que venía: corta el ataque y se ve el salto. O con un resorte: rebota.

## 2. La cámara

[hit_camera.gd](code/hit_camera.gd): un nodo hijo de la `Camera3D`. En una serie de golpes fuertes, del primero al último:

| Qué | Cuánto | Cuándo |
|---|---|---|
| La lente se cierra | 8 a 14° | **En ese cuadro**, y vuelve en unos 0,3 s |
| Se corre | 3,5 a 6 cm, para el lado del golpe y un poco para abajo | Llega en 0,06 s, espera 0,09 y vuelve en medio segundo |
| Se inclina | 3,5 a 5,5° para ese lado | Igual |
| Vibra | 2 a 3,5 cm | Se apaga en 0,2 s. Es el condimento |

- **Se suma antes de dibujar y se saca después.** Lo que mueve la cámara (correr, apuntar, el mouse, un hombro en tercera persona) nunca la ve, y la puntería tampoco: un disparo en el medio del golpe cae donde apuntaba.
- **Un golpe derecho no la inclina**, solo la hunde. Para que se incline, `way` tiene que llevar el lado del brazo.
- **Con otra pieza que hace lo mismo:** si ya hay un `CameraShake`, bajá uno. Dos sacudidas a la vez son ruido.
- `amount` es la perilla para el menú de opciones: hay gente que se marea.

**Se arruina** escribiendo la lente sin sacar lo que se sumó antes: si el juego pone el `fov` en cada cuadro, el efecto queda en nada, o al revés.

## 3. El tiempo

Todo casi parado 0,1 s en uno fuerte, una vez por golpe. Cómo se devuelve sin dejar el juego frenado está en [Cámara y tiempo](../godot-vfx-direction/recipes.md#8-cámara-y-tiempo). `Engine.time_scale` frena a todos: sirve si juega una sola persona, o si los que pelean son los únicos en la pantalla. Si no, frená solo a los dos que chocan: `speed_scale` en 0 en su `AnimationPlayer`, o `active` en `false` en su `AnimationTree`. No con `process_mode`: congela también al `HitRecoil`.

El golpe corre en **segundos de verdad** mientras el juego está frenado. Ahí hay dos trampas:

- **Con el `delta` frenado** la lente se mueve una décima de grado, y parece que no hay efecto. Se divide por `Engine.time_scale`.
- **En el cuadro en que lo frenás, `delta` todavía viene con la velocidad vieja.** Dividido por 0,02 da casi un segundo: el efecto entero se gasta en ese cuadro, que es el del golpe. Se divide por la más alta de las dos velocidades, la de ahora y la del cuadro anterior: es `_real()`, en los tres archivos. En un código propio, copiala.

Las partículas, con `speed_scale = 1.0 / Engine.time_scale` mientras dura. Un `Tween`, con `set_ignore_time_scale()`.

**Dos golpes seguidos:** contá las pausas y soltá recién en la última, como en [Todo junto](#7-todo-junto). Si no, el reloj del primero corta la del segundo.

**Se arruina** frenando en cada golpe chico: el juego parece que se traba.

## 4. Las manos

En primera persona son la mitad del peso. Lo que tenga en las manos **le pega**: se adelanta unos 15 cm en dos cuadros, se queda pegado 0,13 s y vuelve con la cámara.

- **Por abajo.** Si sube hacia el enemigo lo tapa justo en el golpe: bajalo unos 8 cm mientras avanza.
- **Sin sacarle el control a nadie.** Si el jugador está usando esas manos, que la puntería dependa del movimiento del mouse y no de dónde quedó el objeto en la pantalla.

En tercera persona es el arma o el puño: [receta 8](#8-en-tercera-persona-o-con-dos-en-la-pantalla).

**Se arruina** si las manos siguen con su animación como si no hubieran tocado nada.

## 5. La luz

Para lo que quema. [hit_burst.gd](code/hit_burst.gd), con [hit_burst_front.gdshader](code/hit_burst_front.gdshader) y [hit_burst_behind.gdshader](code/hit_burst_behind.gdshader) en la misma carpeta:

| Desde el contacto | Qué se ve | Dónde |
|---|---|---|
| 0 | Una bola blanca en puntas, nunca redonda | En la herida, 0,24 m por delante |
| 0,03 a 0,13 s | Estrella de hebras, columna para arriba y dos manchones a los costados | **Detrás del medio del cuerpo**, 0,4 m |
| hasta 0,4 s | Quedan las hebras de la columna | Detrás |
| 0,1 a 0,75 s | Un chorro de amoladora que cambia de lugar cada 0,09 s, y se enfría | En la herida |

- **Los colores se parten solo en los bordes:** el mismo dibujo tres veces, apenas corrido, uno por canal. El centro queda blanco.
- **Lo demás baja:** `glare` dice cuánto, de 0 a 1. En lo que brilla del enemigo, `energy = 1.0 - 0.85 * burst.glare`.
- **Mismo tamaño en pantalla, no en metros.** De cerca, una estrella de 2 m es la pantalla entera. `HitBurst` se achica y se agranda con la distancia (`full_at_m`, `sizes`).
- **Con halo (glow) prendido, la mitad de energía de la que parece** (`energy`, en los shaders). Con más, las hebras se funden en una bola y la pantalla queda blanca.
- **Contra algo claro** el estallido no se ve: [Contra algo claro](../godot-vfx-direction/recipes.md#9-contra-algo-claro).

**Se arruina** poniéndolo en la herida: es una mancha blanca, y sacar los otros fogonazos no la arregla.

## 6. Los bordes de la pantalla

[struck_screen.gdshader](code/struck_screen.gdshader), en un `ColorRect` que ocupa la pantalla, en un `CanvasLayer` **debajo de la interfaz**. Los bordes se corren hacia afuera y se parten en colores, lo que no brilla se oscurece, y el punto del golpe queda nítido. `much` entra en 1 y baja en medio segundo; en 0, escondé el `ColorRect` y no cuesta nada.

Si el juego ya usa PostKit, los colores partidos y el pulso de la lente salen de su `fire()`: elegí uno, no los dos.

**Se arruina** si tapa la barra de vida, o si queda prendido entre golpe y golpe: es un filtro, no un golpe.

## 7. Todo junto

El juego emite el golpe, desde la física o un `_process` común; un nodo de presentación lo escucha y reparte. Un ejemplo, para una sola persona:

```gdscript
@export var recoil: HitRecoil
@export var burst: HitBurst
@export var hit_camera: HitCamera
@export var struck: ColorRect
## Donde le pegaron y el medio del cuerpo: dos BoneAttachment3D del enemigo.
@export var wound: Node3D
@export var chest: Node3D
@export_range(0.0, 1.0, 0.01, "suffix:s") var freeze_s := 0.1

var _fading: Tween
var _freezes := 0


## `way`: para dónde va el golpe, en el mundo. `strength`: de 0 a 1.
func _on_hit(way: Vector3, strength: float) -> void:
	recoil.hit(way, strength)
	hit_camera.hit(way, strength)
	burst.strike(wound, chest, way, strength)
	_strike_screen()
	_freezes += 1
	Engine.time_scale = 0.02
	await get_tree().create_timer(freeze_s, true, false, true).timeout
	_freezes -= 1
	if _freezes == 0:
		Engine.time_scale = 1.0


func _strike_screen() -> void:
	var at := get_viewport().get_camera_3d().unproject_position(wound.global_position)
	var look := struck.material as ShaderMaterial
	look.set_shader_parameter(&"at", at / get_viewport().get_visible_rect().size)
	look.set_shader_parameter(&"much", 1.0)
	struck.show()
	if _fading:
		_fading.kill()
	_fading = create_tween().set_ignore_time_scale()
	_fading.tween_property(look, "shader_parameter/much", 0.0, 0.5)
	_fading.tween_callback(struck.hide)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
```

**Se arruina** si el daño espera a que termine: el juego ya lo aplicó cuando emitió el golpe.

## 8. En tercera persona, o con dos en la pantalla

Los números salen de medir un muñeco. Todavía nadie lo jugó: son un punto de partida.

- **Los pies se ven.** Con los números de arranque se van unos 70 cm con el cuerpo, y patinan. Que el retroceso lo haga el juego, empujando de verdad y con un paso, y el `HitRecoil` solo doble: `folds` en 0 y `moves_m` en un tercio. Los pies se corren unos 15 cm.
- **Que queden trabados.** Se ven los dos cuerpos: `sticks_s` igual a la pausa (0,1 s). El puño y el pecho siguen juntos, y recién ahí sale. Con 0,045 el cuerpo se va mientras el puño sigue quieto en el aire.
- **Una cámara para los dos:** solo en los golpes fuertes, y con la lente a la mitad. Cerrarla 14° agranda la imagen un 30 %, también para el que no hizo nada.
- **Pantalla partida:** cada cámara con su `HitCamera`. La del que recibe, entera; la del que pega, con menos `strength`.
- **Si el que recibe es alguien que juega**, el cuerpo se dobla y sus botones siguen andando. Cuánto tiempo queda sin poder moverse es una regla del juego, no de esto.
- **El segundo golpe de una serie:** si el juego empuja, el rival quedó más lejos. Que el que pega avance, o le pega al aire.

**Se arruina** si el empuje del juego y el de `HitRecoil` se suman: el cuerpo se va el doble y vuelve la mitad.
