---
description: "Huellas en el barro, la nieve o la arena (addon GroundKit): un suelo que cede, en hasta cuatro capas, con marcas que lo hunden de verdad, terrones, charcos y humedad para la lluvia. Para Forward+ (Mobile también; la web no)."
---

Agregá un **suelo que cede** al **proyecto Godot del juego** con el addon GroundKit:
- un `SoftGround3D` con las capas del juego y su forma;
- un `GroundSteps3D` en cada personaje que deja huellas;
- `press()` para lo demás que apoya (un barril, una rueda, un golpe).

**No** es pasto (`/add-grass`), ni sangre en el piso (`/add-spill`), ni un editor de terrenos. **No** decide cuánto frena el barro.

Cargar: `godot-ground-kit`, `godot-composition-first`.

**Antes de seguir, mirá `rendering/renderer/rendering_method`.** Con Compatibility (y siempre en la web) este suelo no se dibuja: decilo y pará ahí.

Si falta `addons/ground_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT ground_kit
```

Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. ¿Qué materiales hay (barro, nieve, arena, hojarasca, roca) y dónde va cada uno? ¿Hay texturas propias?
2. ¿De dónde salen las alturas: un suelo plano, una imagen, o el generador del juego? ¿Qué área ocupa?
3. ¿Quién deja huellas, con qué pie (borcego, pie descalzo, otro), y qué más marca el suelo?
4. ¿Hay charcos o lluvia?
5. ¿Hay pasto o árboles encima? Entonces, la sombra de contacto (`set_shade`, `shade_feet`).

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] levels/swamp/swamp.tscn           # SoftGround3D: layers, detalle y costo
[~] levels/swamp/swamp.gd             # set_shape(heights, cover, area)
[+] content/ground/mud.tres           # una copia de layers/mud.tres, ajustada para el juego
[~] actors/player/player.tscn         # GroundSteps3D a la altura de los pies, con su mark
[~] actors/player/player_audio.gd     # stepped(where, is_left) → el sonido del paso
```

Arrancá desde `addons/ground_kit/examples/surfaces/surfaces.tscn`.

## 3. Implementar

Seguí [godot-ground-kit](../skills/godot-ground-kit/SKILL.md) y `addons/ground_kit/README.md`.

- Capas y marcas: copias de las del kit en las carpetas del juego, ajustadas en el inspector mientras se ven en el editor.
- Una marca propia: vista desde arriba, el frente hacia arriba, el pie derecho.
- La lluvia sube `wetness` de a poco; un charco en un lugar exacto es la cuarta imagen de `set_shape`.
- Decile a la persona cómo revisarlo: caminar en cada material, y mirar que los dedos vayan hacia adelante.

## 4. Listo cuando

- El suelo no muestra avisos y se ve en el editor.
- Cada personaje deja sus huellas hacia donde camina, y ninguna en un salto.
- El costo entra en el presupuesto del hardware objetivo.
- Nada de reglas del juego dentro de `addons/ground_kit`.

## Antipatrones

- Usarlo en un juego web.
- Editar las capas o las marcas del kit en su lugar.
- Decals de huellas sobre este suelo.
