---
description: "Agrega un tajo, garras, una estela o una forma que brilla y deforma la pantalla, 2D o 3D (StrokeKit)."
---

Agregá un **trazo con efectos** al **proyecto Godot del juego** con el addon StrokeKit:
- un `Stroke3D` o `Stroke2D` en la escena de quien pega, con su línea;
- un `StrokeStyle` propio del juego, copiado del más parecido;
- la llamada que lo dispara, desde el golpe que ya existe.

Después la persona juega y ajusta los valores en el inspector; el agente arma y explica.

**No** es el daño ni la animación del golpe, ni las partículas, el sonido o el temblor (`/add-juicy`).

Cargar: `godot-stroke-kit`, `godot-composition-first`.

Si falta `addons/stroke_kit/`:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT stroke_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá **StrokeKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. ¿Qué lo dispara (un ataque, un hechizo, un dash) y ya existe ese evento en el juego?
2. ¿Qué se tiene que ver? Una referencia ayuda. Ofrecé los ocho estilos: garras, espadazo, medialuna, látigo de fuego, círculo mágico, tinta, grieta de hielo, ráfaga.
3. ¿Sigue un arma o un hueso, va de un lugar a otro, o es una forma fija?
4. ¿Lo tapan las paredes, o va sobre toda la imagen? ¿El juego sale en la web o en teléfonos?

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                          # plugin StrokeKit
[+] actors/ghoul/ghoul_claw.tres           # una copia de styles/claw.tres, ajustada
[~] actors/ghoul/ghoul.tscn                # Claw (Stroke3D): style, width
[~] actors/ghoul/ghoul.gd                  # al pegar: claw.play_between(from, to)
```

## 3. Implementar

Seguí `godot-stroke-kit` y `addons/stroke_kit/README.md`.

- El estilo, copiado a las carpetas del juego: nunca el del kit.
- `width` en el nodo; el ritmo (`arrive_time`, `stick_time`, `follow_time`) contra la animación; después los colores.
- `struck` conectado al sonido y al temblor que ya tenga el juego.
- Decile a la persona dónde mirarlo: el botón **Play** del inspector, y el golpe en el juego.

## 4. Listo cuando

- Ningún trazo muestra avisos y al terminar no queda nada en pantalla.
- Se ve bien con el hit-stop del juego, y sobre la escena más clara y la más oscura.
- Nada de reglas del juego dentro de `addons/stroke_kit`.

## Antipatrones

- Un shader nuevo para cada tajo.
- El daño colgado de `struck` o de `finished`.
- Los números del estilo en el código del juego en vez de un `.tres`.
- Seguir el camino exacto de una mano que pasa por detrás de la cámara: dos puntos y `play_between()`.
