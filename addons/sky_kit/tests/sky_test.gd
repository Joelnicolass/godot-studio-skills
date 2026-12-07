extends RefCounted

## Base of every SkyKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: a WorldEnvironment, a sun and a SkyComposer, in the tree.

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A world with a WorldEnvironment, a sun 30 degrees up toward -Z (its +Z points at it) and a SkyComposer drawing
## `recipe` (null: none set), in the tree under a fresh Node3D. `setup(composer)` runs before it enters the tree.
func composer_in_tree(recipe: SkyRecipe = null, setup := Callable()) -> SkyComposer:
	var holder := Node3D.new()
	holder.name = "Holder"
	var world := WorldEnvironment.new()
	world.name = "World"
	world.environment = Environment.new()
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = Basis.looking_at(-toward(30.0, 0.0))
	holder.add_child(sun)
	var composer := SkyComposer.new()
	composer.name = "Sky"
	composer.recipe = recipe
	holder.add_child(composer)
	if setup.is_valid():
		setup.call(composer)
	tree.root.add_child(holder)
	return composer


## A unit direction `up` degrees over the horizon, turned `around` degrees from -Z toward +X.
func toward(up: float, around: float) -> Vector3:
	var e := deg_to_rad(up)
	var a := deg_to_rad(around)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


## Frees what composer_in_tree() added.
func drop(composer: SkyComposer) -> void:
	var holder := composer.get_parent()
	holder.get_parent().remove_child(holder)
	holder.free()


## A recipe of these layers.
func recipe_of(layers: Array[SkyLayer]) -> SkyRecipe:
	var recipe := SkyRecipe.new()
	recipe.layers = layers
	return recipe


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame
