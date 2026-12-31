---
description: "Hace árboles y arbustos 3D fotorrealistas propios, sólidos y con viento, de día y de noche (TreeKit)."
---

Hacé **árboles o arbustos** para el **proyecto Godot del juego** con el addon TreeKit: hojas sacadas de un árbol escaneado, ramas que crecen buscando luz, tronco sólido y shaders de hojas y corteza.

Esto **no** planta el bosque ni dibuja miles (PropKit, `/add-props`, que además trae ocho árboles listos), **no** es pasto (GrassKit) y **no** sirve para low poly ni pixel art.

Cargar: `godot-vegetation`, `godot-composition-first`.

Si no está `addons/tree_kit/`:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT tree_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá **TreeKit**. Hace falta Blender 4.2 o más nuevo en la máquina: si no está, preguntá antes de instalarlo. Si está cargado `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en una sola tanda:

1. Qué lugar es (selva, arboleda, parque, matorral) y una foto de referencia.
2. ¿Alcanzan los ocho árboles de PropKit? Si sí, `/add-props`.
3. ¿Con las hojas del ejemplo del kit, con escaneos que ya tiene el usuario, o bajando alguno de Poly Haven? Decí cuáles y cuánto pesan, y esperá el OK.
4. Cuántos tipos, de qué alto, y si se ven de noche.
5. Qué renderer y qué kits tiene el juego: PropKit para plantarlos, GrassKit para el viento, ImpostorKit para lo lejano.

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[+] addons/tree_kit/
[+] trees/forest.tres             # TreeRecipe: las especies y sus números
[+] trees/*.glb                   # los escribe «Grow», con leaves_*.png, bark_*.jpg y los materiales
[~] levels/forest/forest.tscn     # dónde van
[~] project.godot                 # plugin TreeKit
```

Los escaneos quedan fuera del juego.

## 3. Implementar

Seguí `godot-vegetation` y `addons/tree_kit/README.md`.

- Las ramas las elige una persona, o las mirás vos en la lámina chica y decís cuáles y por qué.
- Primero un árbol solo, visto a la altura de los ojos; después el resto.
- Lo que cambia con la hora (`night`) lo escribe el juego en todos los materiales de los árboles.

## 4. Listo cuando

- **Check** no avisa nada, o decís por qué ese aviso está bien.
- `tools/look_at_trees.gd` da OK y miraste sus fotos, de día y de noche.
- Se choca contra los troncos y no contra los arbustos.
- La captura del bosque está al lado de la foto de referencia.
