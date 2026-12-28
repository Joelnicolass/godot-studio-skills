---
description: "Agrega fotos en lugar de los modelos lejanos: miles de árboles o casas baratos; 3D, Forward+ (ImpostorKit)."
---

Cambiá los **modelos lejanos por fotos** en el **proyecto Godot del juego** con el addon ImpostorKit:
- un `ImpostorSet` con los modelos y sus fotos;
- un `Impostor3D` en la escena de cada modelo, o `make_field()` para miles.

**No** planta los árboles (`/add-props`), **no** es pasto (`/add-grass`) y **no** arregla un juego lento por otra cosa.

Cargar: `godot-impostor-kit`, `godot-composition-first`.

**Antes de seguir, mirá `rendering/renderer/rendering_method`.** Si no es Forward+ (la web nunca lo es), decilo y pará ahí.

Si falta `addons/impostor_kit/`:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT impostor_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. ¿Qué modelos se ven lejos, cuántos hay y qué altura tienen?
2. ¿Desde cuántos metros se pueden cambiar? ¿La cámara los mira a pie, desde arriba, desde un avión?
3. ¿Quién los planta hoy (una escena, un scatter, código)? De ahí salen los lugares.
4. ¿Dan sombra a lo lejos?

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[+] content/impostors/trees.tres      # ImpostorSet: models, from_m, photo_px
[+] content/impostors/trees_*         # las cuatro fotos, sacadas con el botón
[~] levels/forest/forest.gd           # add_child(trees.make_field(places, which))
[~] actors/house/house.tscn           # Impostor3D al lado del modelo, con real_model
```

Arrancá desde `addons/impostor_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí la skill `godot-impostor-kit` y `addons/impostor_kit/README.md`.

- Medí el frame antes, en el lugar más cargado, con y sin sombras.
- Sacá las fotos con el botón **Take the photos**, o con `tools/take_photos.gd` y una ventana mínima.
- Con miles, el modelo real se va con `hide_far()` o con la distancia que ya tenga su nivel lejano.
- Medí otra vez en el mismo lugar y decí los dos números.

## 4. Listo cuando

- El cambio no se ve al acercarse ni al alejarse.
- El frame bajó, con los dos números a la vista.
- Las fotos están en el repo del juego.
- Nada de reglas del juego dentro de `addons/impostor_kit`.

## Antipatrones

- Usarlo en un juego web o en Mobile.
- Fotos de algo que se mueve o se mira de cerca.
- Sacar las fotos en cada partida.
