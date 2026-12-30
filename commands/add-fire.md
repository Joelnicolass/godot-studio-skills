---
description: "Agrega fuego 2D o 3D: fogata, antorcha, un enemigo en llamas, un aro que se carga, un título que arde (FireKit)."
---

Agregá **fuego** al **proyecto Godot del juego** con el addon FireKit:
- un `Flames3D` o `Flames2D` en la escena de lo que arde;
- un `FlameStyle` del kit, o uno propio del juego copiado del más parecido;
- lo que lo prende y lo apaga, desde el evento que ya existe.

Después la persona juega y ajusta los valores en el inspector; el agente arma y explica.

**No** es el daño por quemadura, ni humo, chispas o explosiones (`/add-juicy`), ni un tajo de fuego (`/add-stroke`).

Cargar: `godot-fire-kit`, `godot-composition-first`.

Si falta `addons/fire_kit/`:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT fire_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. ¿Qué arde: algo quieto (fogata, antorcha), un aro o una carga, un dibujo o un título, o un personaje u objeto?
2. ¿Qué lo prende y qué lo apaga, y ya existe ese evento en el juego?
3. ¿Qué look? Ofrecé los seis: natural, carmesí, gas azul, verde de bruja, negro con violeta, dibujo animado.
4. ¿Alumbra lo que tiene cerca? ¿El juego sale en la web o en teléfonos?

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[+] actors/ghoul/ghoul_fire.tres           # una copia de styles/crimson.tres, ajustada
[~] actors/ghoul/ghoul.tscn                # OnFire (Flames3D): shape Bodies, burning apagado
[~] actors/ghoul/ghoul.gd                  # al quemarse: burning = true y lit de 0 a 1
```

## 3. Implementar

Seguí `godot-fire-kit` y `addons/fire_kit/README.md`.

- `flame_height` primero; después el estilo, copiado a las carpetas del juego si lo ajustás.
- `burning` para prender y apagar; `lit` para hasta dónde llegó; `strength` para cuánto.
- Una luz de la escena en `light`, si alumbra.
- Decile a la persona dónde mirarlo: la vista previa del editor, y el evento en el juego.

## 4. Listo cuando

- Ningún fuego muestra avisos, y apagado no queda ni una llama ni su luz.
- Se ve bien desde la cámara del juego y en movimiento.
- Nada de reglas del juego dentro de `addons/fire_kit`.

## Antipatrones

- Un shader o partículas nuevas para las llamas.
- Esconder el nodo para apagarlo.
- El daño por quemadura colgado de `went_out`.
- Un fuego por cada hueso: un `Flames3D` con `shape` en `Bodies` quema el cuerpo entero.
