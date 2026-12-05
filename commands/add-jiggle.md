---
description: "Mallas blandas que tiemblan (addon JiggleKit): un Jiggle3D dobla en su shader un sombrero, orejas, una cola, una panza o una gelatina mientras se mueve, con resortes, un lado sostenido y esferas para dejarlo fuera del cuerpo; push() para los golpes."
---

Agregá **partes blandas que tiemblan** al **proyecto Godot del juego** con el addon JiggleKit:
- un `Jiggle3D` por parte blanda, con su `held_side`, un profile (un preset o uno propio del juego) y, para algo que se lleva puesto, un `JiggleSphere3D` para lo que no puede atravesar;
- las mallas dibujadas con el shader del kit (el listo, o el propio del juego con el include);
- los golpes, las caídas y los teletransportes del juego llamando a `push()` y `reset()`.

Después la persona juega y corre, salta, gira y recibe golpes; el agente arma y explica.

**No** es una tela que vuela suelta o se rompe, ragdolls ni física. **No** decide qué hace un golpe en el juego.

Cargar: `godot-jiggle-kit`, `godot-composition-first`.

Si falta `addons/jiggle_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT jiggle_kit
```

Habilitá **JiggleKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Qué partes son blandas, en qué personajes o props: un sombrero, pelo, orejas, una cola, una panza, una mochila, una gelatina.
2. Cómo está sostenida cada una: apoyada sobre algo (un sombrero), colgando (orejas, una cola), descansando contra un cuerpo (una panza).
3. Qué tan blanda: apenas (se siente, una mochila), mucho (una gelatina), floja (orejas). Una referencia (un video, un juego) ayuda.
4. Qué no puede atravesar (la cabeza bajo un sombrero, el cuerpo bajo una panza).
5. Las mallas: ¿están separadas del personaje (sin skinning) y tienen vértices suficientes para doblarse? Su material: un `StandardMaterial3D` o un shader del juego.
6. Qué más la sacude además del movimiento: golpes, caídas, explosiones; y cuándo se teletransporta o reaparece.

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin JiggleKit
[~] characters/player/player.tscn                  # Hat (Jiggle3D) y HeadBall (JiggleSphere3D) en el BoneAttachment3D de la cabeza
[+] characters/player/hat_profile.tres             # JiggleProfile desde presets/hat.tres, ajustado
[~] characters/player/hat_material.tres            # ShaderMaterial: el shader del juego con el include del kit
[~] shaders/toon.gdshader                          # #include jiggle.gdshaderinc + jiggle_bend() primero en vertex()
[~] characters/player/player.gd                    # %Hat.push(...) en un golpe y en una caída, %Hat.reset() en el respawn
```

Arrancá desde `addons/jiggle_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí [godot-jiggle-kit](../skills/godot-jiggle-kit/SKILL.md) y `addons/jiggle_kit/README.md`.

- Un `Jiggle3D` por parte blanda, con sus mallas debajo; `held_side` según el alcance; un preset en `profile`, ajustado con **Wobble** y guardado como `.tres` del juego si se comparte.
- El material de las mallas: el shader del juego con el include y `jiggle_bend()`, o `jiggle_standard.gdshader`. Subdividí una malla que tiene pocos vértices.
- Un `JiggleSphere3D` bajo la cabeza o el cuerpo (**Fit to parent mesh**, un poco más grande), en `colliders`.
- El golpe del juego llama a `push(direction * speed, hit_point)`; una caída a `push(Vector3.UP * speed)`; un teletransporte o un respawn a `reset()`.
- Un tinte: sobre `Jiggle3D.own_material(mesh)`, nunca sobre el material compartido.
- Decile a la persona cómo revisarlo: seleccionar cada Jiggle3D y apretar **Wobble**; después jugar: correr, girar, saltar, recibir un golpe.

## 4. Listo cuando

- Ningún `Jiggle3D` muestra avisos; su grilla cubre las mallas blandas con la capa sostenida del lado correcto.
- Jugando se queda atrás, se pasa y se acomoda, y nunca atraviesa la cabeza ni el cuerpo.
- El build web o el teléfono, si el juego tiene uno, se ve igual.
- Nada de reglas del juego dentro de `addons/jiggle_kit`.

## Antipatrones

- Un `SoftBody3D` o huesos solo para que un prop tiemble.
- Una malla con skinning como parte blanda: separala y enganchala.
- Pintar el material compartido en vez de `own_material(mesh)`.
- Los números del movimiento en el código del juego en vez de un profile.
