---
description: "Pelo y pelaje (addon HairKit): cards de pelo puestas sobre un personaje por un script de Blender, texturas de pelos a partir de unos pocos números, shaders de pelo de cards, físico y toon sin ordenar, capas de pelaje sobre cualquier malla con UVs, y mechones que se balancean con spring bones y viento."
---

Agregá **pelo o pelaje** al **proyecto Godot del juego** con el addon HairKit:
- cards de pelo en cada personaje que necesita pelo (puestas por el script de Blender del kit, desde otro programa, o unas pocas `HairCardMesh`), con cejas y pestañas si se piden;
- un material por look desde los presets del kit, guardado como `.tres` propio del juego cuando se ajusta;
- un `HairLocks3D` bajo cada esqueleto con mechones, sus colisiones, y el viento y las sacudidas del juego pasados a él;
- un `HairShells3D` en cada malla a la que le crece pelaje.

Después la persona juega y mira; el agente arma y explica.

**No** es el modelo de la cabeza o del cuerpo, la ropa, la animación, ni lo que significa el pelo para el juego.

Cargar: `godot-hair-kit`, `godot-composition-first`.

Si falta `addons/hair_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT hair_kit
```

Habilitá **HairKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Qué personajes (o criaturas, props) llevan pelo o pelaje, y qué tan cerca llega la cámara.
2. El estilo de cada uno: largo y suelto, un bob, flequillo, una cola de caballo, un afro, una trenza, cejas y pestañas, barba de días, pelaje; y el look: realista (cards o physical), anime o toon. Una referencia ayuda.
3. Los colores: naturales (rubio, castaño, negro, colorado, canoso) o teñidos.
4. De dónde vienen los modelos: Blender (el script del kit pone las cards; preguntá antes de usar un MCP de Blender), otro programa que ya trae pelo (los nombres de sus huesos), o una malla que solo necesita pelaje.
5. Movimiento: ¿se balancea, vuela con el viento del juego, reacciona a golpes o saltos? Qué no tiene que atravesar (hombros, un cuello de ropa, un sombrero).
6. El renderer y las plataformas (Compatibility y la web, Forward+, Mobile; ¿TAA o FSR 2 prendidos?).

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin HairKit
[~] art/hero/hero.blend                            # grupo Scalp; hair_cards.py --style lank,brows,lashes
[~] art/hero/hero.glb                              # exportado con el pelo y los huesos de sus mechones
[+] characters/hero/hero_hair.tres                 # desde presets/materials/physical_brown.tres, ajustado
[~] characters/hero/hero.tscn                      # Material Override en Hair, Brows, Lashes; HairLocks3D + colisiones
[~] characters/hero/hero.gd                        # %HairLocks3D.shake() cuando recibe un golpe
[~] world/weather.gd                               # pasa su viento a cada HairLocks3D
[~] creatures/wolf/wolf.tscn                       # HairShells3D bajo el cuerpo, fur_short
```

Arrancá desde `addons/hair_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí [godot-hair-kit](../skills/godot-hair-kit/SKILL.md) y `addons/hair_kit/README.md`.

- Cards: corré `blender/hair_cards.py` sobre el personaje (`--head`, `--armature`, `--style`, `--seed`, `--out`), o revisá las cards de otro programa contra el contrato de cards del README.
- Un preset en el **Material Override** de cada malla de pelo; los looks ajustados guardados como `.tres` del juego.
- `HairLocks3D` bajo el `Skeleton3D` con sus colisiones en sus huesos; el viento del juego en `wind`, `shake()` en los golpes.
- `HairShells3D` bajo cada malla peluda, un material `fur_*`, el material del padre con el color de la raíz del pelaje.
- Decile a la persona cómo revisarlo: abrir el personaje, seleccionar `HairLocks3D` (nombra los mechones que encontró) y apretar **Shake**; después jugar y girar al personaje, pegarle, cambiar el viento.

## 4. Listo cuando

- Ningún `HairLocks3D` ni `HairShells3D` muestra avisos; los materiales se ven en el editor.
- Jugando, el pelo se balancea y se acomoda, se mantiene fuera de la cabeza y de los hombros, vuela con el viento; sin parpadeo, sin pelo que se desvanece de lejos, sin escalones en la línea del pelo.
- Nada de reglas del juego dentro de `addons/hair_kit`.

## Antipatrones

- Alpha Blend en una cabeza entera de cards.
- Texturas de pelos pintadas a mano cuando un `HairStrands` las hornea.
- Los números del pelo en el código del juego en vez de un `.tres`.
- Spring bones armados una cadena a la vez.
