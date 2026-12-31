# TreeKit changes

## 0.1.1

- `full` comes at 0.84 instead of 0.88: the last points of density double the leaves and hardly show. A tree that did not have it written comes out with fewer cards; for the one from before, write 0.88.
- **Grow** tells you when a bit less `full` saves a lot, and the README says what each point costs.
- The example, with 41% fewer triangles in its crowns.

## 0.1.0

First version:

- **The program** (`blender/tree_maker.py`), which runs with Blender and without Godot, from a recipe in `.json`. `leaves` takes whole branches out of a scanned tree and shows them numbered; `grow` makes the sheet of leaves and the trees as `.glb`; `check` says in numbers what gives each one away. It needs nothing but Blender.
- **The trees**: limbs that grow looking for light, one or several stems, a solid trunk, normals by clump, how much sky gets to each leaf, and the wind painted in. How thick the crown is is a single number (`full`): each new card goes where the sky shows.
- **In Godot**: `TreeRecipe` with its three buttons, `TreeSpecies`, and `TreeScan`, where branches are chosen with a click. It puts the materials and the imports in place. `tools/make_trees.gd` does the same without the editor.
- **Shaders** for leaves and bark: light through the leaves, night, and wind at three scales that does not smear with TAA, FSR 2 or MetalFX. With hooks for the game's wind and for what takes the place of the tree far away.
- `tools/look_at_trees.gd`: how bright by day and by night, and how sharp in motion, with a sheet of pictures.
- Example: a grove with four species, their leaves and their bark.
