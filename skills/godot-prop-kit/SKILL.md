---
name: godot-prop-kit
description: >-
  Árboles, rocas y arbustos: ocho árboles 3D listos, plantar un bosque y su navmesh; 2D o 3D. Addon
  PropKit: reparte props sobre el suelo como nodos guardados (bosques, claros, zonas prohibidas, una
  máscara pintada), dibuja miles en lotes y hornea el navmesh por zonas, que se rehornean solas
  donde algo cambió. Usar para un bosque, vegetación, props plantados, árboles que se atraviesan,
  un navmesh que cortan los props, rehorneados lentos, regiones conexas o /add-props. No es pasto
  ni el viento de las hojas (GrassKit), ni lo que hace un prop en el juego. Árboles hasta el
  horizonte: ImpostorKit. Hacer un árbol propio: godot-vegetation.
---

# Godot — props y su navmesh (PropKit)

Addon `addons/prop_kit/` en el proyecto del **juego**. Referencia: `addons/prop_kit/README.md`; API por pieza: [api.md](api.md).

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project prop_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá el plugin **PropKit**. Pedido acotado: `/add-props`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Tres piezas, cada una por su cuenta.** Scatter (`PropScatter3D` / `PropScatter2D`), dibujo en lotes (`PropBatch3D`) y el navmesh por zonas (`PropNavZones3D` / `PropNavZones2D`). Un juego usa una, dos o las tres.
- **¿Nodos o props por código?** Props que se editan a mano, se talan o cortan el navmesh: nodos, con `PropScatter3D` y `PropBatch3D`. Miles que calcula el juego: `PropField3D`, `field.add(escena, lugar)` por cada uno y `field.build()` al final; `square_m` 0 para árboles (cada uno cambia de nivel a su distancia), 10 a 30 para helechos o piedras (en lotes). No escribas un MultiMesh a mano para esto. Una opción gráfica de "vegetación" es `amount_ratio` (0 a 1, en el momento, sin volver a plantar); en red, sólo en campos sin `is_solid`.
- **Que se choquen: `is_solid` en el `PropField3D`.** Usa el `StaticBody3D` con sus `CollisionShape3D` de la escena del prop (los árboles del kit ya lo traen; a un `.glb` propio ponele uno en una escena que lo contenga). Todos son sólidos siempre, cerca o lejos, también para los rayos y en un servidor sin pantalla. No agregues un `StaticBody3D` por prop ni prendas y apagues cuerpos por distancia: 2200 árboles pesan 3 MB. Un árbol inclinado o de varios troncos lleva varias cápsulas a lo largo del tronco, hasta unos 2 m. Escala pareja.
- **Si el juego no tiene árboles, el kit trae ocho.** `trees/*.tscn` (`buttress`, `straight`, `leaning`, `stems`, de a dos) van en las variantes de un `PropScatter3D`, con collider del tronco y el grupo `prop_obstruction` puestos. Hasta dónde llega cada nivel se cambia en `trees/levels.tres` (`near_m`, `far_m`, `melt_m`, `shadow_m`), uno para todos. Si el piso del bosque queda en sombra pareja, `gaps` en `trees/shadow_leaves.tres` deja entrar manchas de sol: no saques árboles ni bajes la sombra para eso. No los pongas en un `PropBatch3D`: los deja afuera, porque cada uno necesita su propia distancia; miles van en un `PropField3D`. **Hacer** árboles propios que pasen por una foto: skill [godot-vegetation](../godot-vegetation/SKILL.md); van directo en un `PropField3D`. Un árbol propio con niveles: una escena con mallas llamadas `Near`, `Middle`, `Crown`, `Far` y `Shadow` (las que tenga) en el `model` de un `PropTree3D`. Pesan 57 MB: un juego que no los usa borra `trees/`, `examples/trees_3d/` y `tests/test_trees.gd`. Árboles hasta el horizonte, en Forward+: `far_m` donde empiezan las fotos de [godot-impostor-kit](../godot-impostor-kit/SKILL.md).
- **Los props son nodos de la escena.** Un scatter planta hijos guardados: se editan con el gizmo, y se vuelve a plantar solo para reemplazarlos todos. Nunca generes props en el juego "para ahorrar la escena" cuando tienen que cortar el navmesh igual en todos los peers; el scatter ya es determinista.
- **El suelo es un contrato.** `PropFlatGround`, `PropRayGround` (3D, cualquier collider) o un script del juego que `extends PropGround` con `@tool`. El kit nunca nombra una clase del juego: las zonas prohibidas son grupos (`PropKeepOut`).
- **Los props cortan el navmesh como obstrucciones, no como geometría.** Cada escena de prop pone el grupo `prop_obstruction`, y su capa de colisión queda fuera de la máscara de colisión de la plantilla del navmesh.
- **El navmesh sigue a sus props.** Liberar o agregar un prop rehornea sus zonas solo (`follow_props`). Solo un prop que se movió (`rebake_prop(prop)`) o un cambio del suelo o de un edificio (`rebake(position, radius)`) necesitan una llamada. Caminos: `if not nav.is_ready(): await nav.updated`.
- **Ningún kit depende de otro.** PropKit no tiene red: un scatter determinista da los mismos props en todos los peers. Un cambio en el juego viaja como dato del juego por el transporte del juego, cada peer lo hace, y `apply_mode` MANUAL más `apply()` lo aplica en el mismo tick.
- **Las distancias van en unidades del mundo**: metros en 3D, píxeles en 2D (`spacing`, `zone_size`, `merge_gap`).

## Árbol

```
World                    # source_root del navmesh
├── Ground               # colisión en una capa que el navmesh parsea
├── Forest               # PropScatter3D (sus hijos: los props, grupo prop_obstruction, su propia capa)
└── Camps/…              # nodos en un grupo que el scatter respeta
Batch                    # PropBatch3D (props = [Forest])
Nav                      # PropNavZones3D (plantilla navigation_mesh, .res guardado)
```

Arrancá desde `addons/prop_kit/examples/minimal_3d/minimal_3d.tscn` (lo mínimo: scatter sobre un `PropFlatGround` con un `PropKeepOut` y un `PropBatch3D`), `forest_3d/forest_3d.tscn` (más el navmesh por zonas), `trees_3d/trees_3d.tscn` (un bosque con los árboles del kit) o `grove_2d/grove_2d.tscn` (2D, un suelo propio).

## Qué va dónde

| Kit | Juego |
|---|---|
| Dónde va cada prop, cuántos, qué variante | Qué es un prop (vida, botín, una animación de tala) |
| Dibujarlos barato | Sus mallas y materiales; otro aspecto por bioma (`mesh_of`); datos por instancia para sus shaders (`custom_data_of`, por ejemplo un `GrassSway` de GrassKit para que sus árboles se mezan) |
| Obstrucciones, zonas, rehorneados, el índice | Cuándo rehornear, el transporte, el tick en que se aplica |
| El contrato del suelo (`PropGround`) | Los datos del terreno detrás |

## Listo cuando

- «Scatter» llena el área: ninguno dentro de una zona prohibida, ninguno sobre una máscara prohibida, el mismo resultado dos veces.
- «Bake» guarda `<escena>_nav.res` y el inspector no muestra avisos; F6 lo carga sin hornear (`stats.zones_baked` 0) y un camino rodea los props.
- Liberar un prop rehornea solo sus zonas (`stats.zones_baked` < `zones_total`, `parse_ms` 0).
- En CI, `godot --headless --path . res://addons/prop_kit/tools/bake_scene.tscn -- --scene=… --check` sale con 0: el horneado commiteado coincide con uno nuevo.
- `godot --headless --path propkit_lab --script res://addons/prop_kit/tests/prop_test_runner.gd` da `PROPKIT TESTS PASS` (en el repo del kit).

## Anti-patrones

- Props parseados como geometría del navmesh: su capa está en la máscara de la plantilla, así el horneado paga dos veces. El kit avisa una vez.
- Volver a hornear una NavigationRegion3D gigante en cada cambio en vez de usar zonas.
- Llamar a `rebake()` después de liberar un prop: el nodo ya sigue a sus props, y `rebake` vuelve a parsear la geometría para nada.
- Pedir caminos antes de `is_ready()`.
- `merge_gap` más grande que el diámetro del agente: cierra pasos por los que un agente podría caminar.
- Un script de suelo sin `@tool`: el scatter no lo puede llamar en el editor.
