---
name: godot-rapier
description: >-
  Cambia el motor de física de un proyecto Godot 4 por Godot Rapier, 2D o 3D:
  choques fantasma entre tiles, pilas que tiemblan, líquidos con partículas,
  guardar y restaurar el estado exacto de la física, y la misma simulación en
  máquinas distintas. Usar cuando aparece uno de esos problemas, para rollback
  o rebobinar, o cuando el usuario nombra Rapier. No lo ofrezcas para un juego
  cuya física ya anda. Preguntá antes de instalar.
---

# Godot — física con Rapier

[Godot Rapier](https://godot.rapier.rs) (MIT) reemplaza el motor de física del proyecto por [Rapier](https://github.com/dimforge/rapier). Los nodos (`CharacterBody2D`, `RigidBody3D`, `Area2D`…) y tu código siguen iguales. Corre en escritorio, teléfonos y web. La **0.36.2** es la primera con soporte de Godot 4.8.

## Cuándo ofrecerlo

| Problema | Antes, probá | Rapier |
|---|---|---|
| Un personaje 2D se traba en la unión de dos tiles | Una sola forma de colisión para el piso | Sí |
| Una pila de cajas tiembla o se cae sola | Más **Solver Iterations** en Project Settings; en 3D, Jolt | Sí |
| Agua, lava o baba que choca con el mundo | Partículas o un shader, si es solo decoración | Sí: `Fluid2D`, `Fluid3D` |
| Rebobinar o volver a un checkpoint exacto | Guardar posiciones y velocidades, si alcanza | Sí |
| La misma simulación en máquinas distintas | Que decida el host y mande el resultado | Sí, solo la física |

Un multiplayer donde manda el host **no** necesita física determinista: [godot-mp-kit](../godot-mp-kit/SKILL.md).

## Antes (obligatorio)

1. Decí el costo: cambia **toda** la física. Saltos, fricción y rebotes se sienten distinto y se vuelven a ajustar.
2. Decí el peso: unos 110 MB el addon 2D y 125 MB el 3D, con todas las plataformas.
3. Mirá si el juego usa algo que Rapier no tiene:
   - No hay `SoftBody3D`.
   - **No hay choques de un solo lado.** Si la máscara de A incluye la capa de B, chocan los dos, aunque B no mire a A.
   - No anda con un Godot compilado en doble precisión.
   - El 3D está menos completo que el 2D ([progreso](https://godot.rapier.rs/docs/progress/)).
4. Hacelo en una rama, con el juego ya jugable, para comparar.

## Instalar (solo con OK)

1. Pestaña **Asset Store** del editor: *Rapier Physics 2D* o *Rapier Physics 3D*. O la [última entrega](https://github.com/appsinacup/godot-rapier-physics/releases/latest): copiá solo su carpeta `addons`.
2. Reiniciá el editor.
3. Project Settings, con **Advanced Settings** › Physics › 2D o 3D › **Physics Engine**: `Rapier2D` o `Rapier3D`.
4. Jugá lo que ya andaba antes de tocar otra cosa.

Para volver atrás: `DEFAULT` en esa opción, y borrar el addon.

Pilas que se corren: Project Settings › Physics › Rapier › Solver, subí **Num Internal Pgs Iterations** y **Num Internal Stabilization Iterations** juntas (4 y 4), a cambio de algo más de tiempo por paso.

## Líquidos

1. Un nodo `Fluid2D` con el script `addons/godot-rapier2d/fluid_2d_rectangle.gd` (o `fluid_2d_circle.gd`). Los puntos aparecen al **cambiar** el tamaño en el inspector. En 3D: `addons/godot-rapier3d/fluid_3d_box.gd` y `fluid_3d_sphere.gd`. Una canilla: `faucet_2d.gd`, `faucet_3d.gd`.
2. **Density** en 1000, y en **Effects** la tensión superficial, la viscosidad (baba) o la elasticidad (gelatina). Subí de a poco: un valor muy alto hace explotar el líquido.
3. Dibujarlo: `Fluid2DRenderer` o `Fluid3DRenderer` (rápido), o `Fluid2DShaderRenderer`, que pide una `Camera2D`. Para ver los puntos, **Debug Draw**.

Cada partícula cuesta: pocas y grandes. El tamaño está en Project Settings › Physics › Rapier › Fluid.

## Guardar y volver

Un nodo `RapierStateManager2D` (o `3D`). Guarda la física, no los nodos: **la escena tiene que tener los mismos cuerpos** que al guardar. Si algo nació o murió en el medio, recargá la escena y después importá.

```gdscript
@onready var _states: RapierStateManager2D = $RapierStateManager2D


func save_physics() -> Variant:
	return _states.export_state(get_world_2d().space, "RustBincode")


func load_physics(state: Variant) -> void:
	_states.import_state(get_world_2d().space, state)
```

Para checkpoints seguidos, sin archivo: `cache_state(space, "checkpoint")` y `load_cached_state(space, index)`, con el índice de `ordered_cache_tags().find("checkpoint")`. Cada copia guarda el mundo entero: poné un tope en **Max Cache Length**.

## Determinismo

La física da lo mismo en todas las plataformas **si recibe lo mismo**. La entrada, las animaciones, los scripts y el orden de los nodos siguen a tu cargo. Para probarlo: [godot-determinism](../godot-determinism/SKILL.md). Para avanzar pasos a mano (rollback): `PhysicsServer2D.space_set_active(space, false)`, `RapierPhysicsServer2D.space_step(space, delta)` y `RapierPhysicsServer2D.space_flush_queries(space)`.

## Anti-patrones

- Cambiar el motor para arreglar un salto que se siente mal: eso son [las perillas del salto](../godot-platformer-2d/SKILL.md).
- Cambiarlo cerca del lanzamiento.
- Prometer lockstep porque «Rapier es determinista».
- Usar `Fluid2D` para un charco decorativo.

No se probó en este kit: sale de la documentación de la 0.36.2.
