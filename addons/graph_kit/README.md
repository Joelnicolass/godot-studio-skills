# <img src="icons/graph_kit.svg" width="32" height="32" alt=""> GraphKit

Points joined by links, for any game: rooms and doors, cities and roads, the lines of a dialogue. Links go both ways or only one, and they open and close during the game.

GraphKit has **no** game rules, network or autoload: what each point means and when something closes is up to your game.

## Install

```bash
./install.sh --addon /path/to/godot-project graph_kit
```

There is nothing to set up.

## With a node

1. Add a `LinkGraph3D` (or a `LinkGraph2D`) to your scene.
2. Give it your scene for the points and your scene for the links. They need no script. With no scenes, it draws lines.
3. Pick in the inspector how many points, the spacing, the seed (`rng_seed`) and, if you want, the width of the curves.

When your game decides, change something: `$LinkGraph3D.graph.change_one()`.

## With a function

```gdscript
var graph := LinkGraph.organic(20, 10.0, rng)  # 20 points, 10 or more apart
var graph := LinkGraph.grid(5, 4, 10.0)        # 5 columns and 4 rows
```

`rng` is your game's `RandomNumberGenerator`. The kit creates none: that way, with the same seed, the whole game repeats the same.

Or by hand, one point and one link at a time:

```gdscript
var graph := LinkGraph.new()
var inn := graph.add_point(Vector2(0, 0))
var port := graph.add_point(Vector2(50, 0))
var road := graph.add_link(inn, port)

graph.find_path(inn, port)  # [inn, port]
graph.close(road)
graph.find_path(inn, port)  # []
```

## Examples

**A dialogue.** It needs no positions, and each link goes one way only:

```gdscript
var talk := LinkGraph.new()
var hello := talk.add_point(Vector2.ZERO, "Hello.")
var secret := talk.add_point(Vector2.ZERO, "Keep it down!")
var ask := talk.add_link(hello, secret, true, "I know who you are.")
talk.close(ask)       # until the player finds out
talk.exits_of(hello)  # the answers there are now; their text is in talk.link_data
```

**Roads with a toll.** You say what each link costs:

```gdscript
roads.find_path(a, b)                   # the one with fewest links
roads.find_path(a, b, roads.length_of)  # the shortest
roads.find_path(a, b, func(link): return roads.link_data[link]["toll"])  # the cheapest
```

**A maze that changes.** Nothing gets cut off:

```gdscript
graph.close_some(6)   # closes 6 at random
graph.change_one()    # closes one and opens another
```

The chance comes from `graph.rng`: `organic` leaves there the one you gave it. On a graph made by hand or with `grid`, set it first (`graph.rng = rng`).

**Curved trails.** One call, and from a point you cannot see the next one:

```gdscript
LinkCurves.bend(graph, 5.0, 2.0)                 # points of radius 5, trails 2 wide
LinkCurves.sides(graph.line_of(link), 2.0, 5.0)  # where the two walls go
```

`examples/minimal/minimal.tscn` (F6): 20 points with their curved links and the map in the corner. **New** makes another one and **Change** closes a link and opens another.

## Worth knowing

- **They are numbers.** Each point and each link is a number that is never used again. What your game wants to keep about each one goes in `point_data` and `link_data`.
- **`close` does what you ask**, even if it cuts the way. If you care, ask `can_close` first: it says no when there is no other way or when a point would be left with fewer exits than `min_exits`. `close_some` and `change_one` already ask.
- **`weight` says what is likelier** in `close_some` and `change_one`: a `func(link: int) -> float` where 2 is twice as likely as 1, and 0 is never. It serves to leave alone the link where the player is.
- **The same seed always gives the same**, the graph and its changes. The node makes its generator with `rng_seed` (0: a seed of its own, different each time). To use your game's, set it in `rng`: from then on, `rng_seed` does not touch it.
- **When saving**, `to_dict()` leaves the `rng` out, because it is your game's: save its `seed` and its `state` with the rest, and pass it when loading, `LinkGraph.from_dict(saved, rng)`. In JSON save them as text (`str(rng.state)`): they are very long numbers and JSON rounds them.
- **Curves.** `bend` uses the gentlest curve that hides the view without coming near another point or another link. If none hides it, it uses the gentlest that fits. It returns the links where none fitted: they stay straight even if they touch something, and you decide whether to take them out. The node leaves them.
- **The copy of a link** stands in the middle of it, with its X towards the second point. If its script has `func build(map, number)`, it gets its number; with `map.sides_of(number)` it has the walls as seen from there. If it has `is_open`, it follows the link.
- **The copies are made again** when a point or a link is added, taken out or moved: whatever you keep in them is lost, so keep it in `point_data` and `link_data`. Opening and closing does not remake them.
- **Your graph wins over the inspector.** Once you set `graph`, the inspector's numbers no longer make another.
- **Size.** It is meant for maps of up to a few hundred points.

## API

| `LinkGraph` | |
| --- | --- |
| `organic(count, spacing, rng)`, `grid(columns, rows, spacing)`, `from_positions(positions)` | A graph with one call |
| `add_point(at, data)`, `add_link(from, to, one_way, data)`, `remove_point`, `remove_link`, `move_point`, `set_line` | Making it by hand |
| `open(link)`, `close(link)`, `can_close(link)`, `close_some(count, weight)`, `change_one(weight)` | Opening and closing |
| `points()`, `links()`, `open_links()`, `closed_links()` | Going through it |
| `exits_of(point)`, `neighbors_of(point)`, `links_of(point)`, `link_between(from, to, cost)`, `ends_of(link)`, `other_end(link, point)` | What joins what |
| `has_point`, `position_of`, `line_of(link, from)`, `length_of`, `is_open`, `is_one_way` | What each one is like |
| `find_path(from, to, cost)`, `distances_from(from, cost)`, `can_reach(from, to)`, `is_whole()` | Paths |
| `nearest_point(at)`, `nearest_link(at)` | Where the player is |
| `to_dict()`, `from_dict(saved, rng)` | Saving |
| `point_data`, `link_data`, `min_exits`, `rng` | Properties |
| `link_opened(link)`, `link_closed(link)`, `changed` | Signals |

| The rest | |
| --- | --- |
| `LinkGraph2D`, `LinkGraph3D` | `graph`, `rng_seed`, `rng`, `rebuild()`, `to_graph(world_position)`, `line_of(link)`, `sides_of(link)`, signal `rebuilt` |
| `LinkGraphMap` (Control) | Draws a graph: `graph`, `path`, `point_colors`, `set_marker(at, angle)`, `to_map(at)` |
| `LinkCurves` | `bend(graph, radius, width)`, `sides(line, width, radius)`, `hides(line, width, radius)` |
| `LinkLayout` | `scatter(count, spacing, rng)`, `neighbors(positions)`: the positions and the pairs of `organic` on their own |

## Tests

```bash
godot --headless --path <project> --script res://addons/graph_kit/tests/graph_test_runner.gd
```
