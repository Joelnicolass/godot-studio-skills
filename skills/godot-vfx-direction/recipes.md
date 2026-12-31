# Recipes

The numbers are to start from: they go into `@export` and are tuned by playing. The metres are for something the size of a person, seen from 3 to 6 metres away in first person. Bigger or farther, scale them together. In 2D, or with another camera, turn them into heights of the screen: a metre there is about a seventh of it.

1. [Snapping shut](#1-snapping-shut) · 2. [Copies along the way](#2-copies-along-the-way) · 3. [Fire that frays](#3-fire-that-frays) · 4. [Air that bends](#4-air-that-bends) · 5. [Dramatic LUT](#5-dramatic-lut) · 6. [Resist, go quiet, break](#6-resist-go-quiet-break) · 7. [Sparks](#7-sparks) · 8. [Camera and time](#8-camera-and-time) · 9. [Against something bright](#9-against-something-bright) · 10. [An attack that reads](#10-an-attack-that-reads) · 11. [Sound](#11-sound)

## 1. Snapping shut

For something that traps, encloses, marks or goes back to its owner: a ring, a shield, a hand, a sight. Code, 2D or 3D: [snap_shut.gd](code/snap_shut.gd), with its numbers in the inspector.

| Stretch | How long | Shape |
|---|---|---|
| It gathers itself: it **opens** by 12% of the way it has to go | 0.16 s | `sin`, slows down at the end |
| It closes | 0.13 s | cubed, faster and faster |
| It goes 5% past and trembles | ~0.5 s | `exp(-8t) · cos(30t)`. With 20% it reads as growing back |

- On the frame it closes: glow, sparks, distortion ×5 (down in 0.6 s), colour, and **whoever is trapped writhes there**, not when it was charged.
- The position travels with the curve too. If only the size changes, it looks like a zoom.
- **It closes only once.** It stays small until the moment is over. If it goes back to its owner or appears big again, it looks as if it had failed.
- **With a limit on screen.** Something closed on an enemy that gets closer grows again by itself. Shrink the radius with the distance, down to what surrounds the body: `clampf(tan(deg_to_rad(14.0)) * distance, body_radius, shut_radius)`.
- **If it gets into something** (the hand, the weapon, a chest), `overshoot` at 0, or it goes through it: the one that trembles and lights up is whoever takes it, with `tremble_at()`.
- **If it begins close** (something picked up by touching it), 12% is not seen: raise `gather` up to 0.5.

**It is ruined** by a `lerp` towards the target on every frame: it starts fast and arrives braking, exactly the wrong way round.

## 2. Copies along the way

While it travels it leaves 3 to 5 still copies of itself that fade in 0.3 s (glow = what is left, squared). They show the speed with no blur and fill the few frames the travel lasts. They are equal meshes or sprites with `top_level = true`, made once and reused in turns. In a travel of less than a body they are not needed.

**It is ruined** if they go on outside the travel: they are clutter.

## 3. Fire that frays

The fire that convinces is the one that **remembers where it was**: the flames stay behind and rise from there. That is [FireKit](../godot-fire-kit/SKILL.md), with rings, lines, drawings and bodies; do not write it by hand.

- **It rises and cools.** Stuck to the body while it lives. As it dies it comes off at 2 to 4 m/s and takes some six times longer to cool: that is where the tongues show.
- **Of a single hue.** White only in the core, then the game's colour, then nearly black.
- **It gives light.** A light in the same place, with the same flicker. The tinted ground is half the effect.
- **From afar it goes dull** if there is mist, which eats it. Add 20% of glow per metre, and see that it does not burn out.
- If it draws something (a rune, a symbol), let the fire be born from the line and come loose from it: neither the drawing alone, nor a flame that covers it.
- **Half buried**, at the distance of a body that stands on the ground: the floor cuts the flames in a straight line. In a shader of your own, turn the depth test off and compare by hand with [over_ground.gdshaderinc](code/over_ground.gdshaderinc): it lets the ground through, and the rest still hides it. FireKit's nodes do not do it: raise them until they rest on it.

**It is ruined** by flames all as long and at the same pace, or by a fire that lights nothing.

## 4. Air that bends

Hot air is seen because it shifts the colours: red bends more than blue. Two ways, which add up. They are for 3D; in 2D, what bends the picture is [StrokeKit](../godot-stroke-kit/SKILL.md), or nothing:

| | What it bends | When |
|---|---|---|
| [heat_air.gdshaderinc](code/heat_air.gdshaderinc), in the flame's shader | What is opaque behind it | A flame with a shader of its own. Cheap |
| [heat_tongues.gd](code/heat_tongues.gd), with [FilterKit](../godot-filter-kit/SKILL.md) | The whole picture, embers and rain included | The hit, the death, the power |

- **The shape is everything.** Several small sources (3 to 8), on the bones of a body or rising like tongues, each at its own pace, with a frayed outline. A single source is a circle and always shows.
- **Against something plain it is not seen**: even mist or sky have nothing to bend. Let it pass in front of an edge, a light, the ground, or the fire itself.
- **In black and white**, the colours FilterKit splits stay (it keeps them until after its `mono`). The ones a material of the scene splits turn grey.
- **It leaves with the fire** (0.7 s; `heat` in `heat_tongues.gd`). If it lasts longer, blue and yellow stains are left floating.
- Look after what the player has to read or use: the air must not boil there (nothing closer than 1.5 m, all of it at 2.5 m).

Strengths to start from, with 1 as "it shows": at rest 0.35 · burning 0.8 · aimed at 1.8 · trapped 3.2 · dying 5.5.

**It is ruined** by a `ScreenFilter` whose style does not warp (`warp_bend` and `warp_smear` at 0): nothing is seen.

## 5. Dramatic LUT

**To try, not to take for granted:** in the game this skill comes from it was built, it worked, and whoever directs preferred to leave the usual picture. Show it with and without.

A LUT for the strong moments: [dramatic_lut.py](code/dramatic_lut.py) (Python with numpy and Pillow; ask before installing them). Closed blacks, hard lights, and the game's colour deeper; what is nearly grey, fully grey. The strip goes into FilterKit's `lut_picture`, through `overrides`.

- **It comes in at once** on the frame of the hit and **stays at 0.6** while the tension lasts. It leaves in half a second or more.
- **The game has no everyday LUT:** move `lut_strength`.
- **It already has one:** the filter mixes a LUT with the picture, not a LUT with another. While loading, make some 10 strips between the everyday one (at the strength the game uses) and the dramatic one, and go from one to the next: no jump is seen. In GDScript they take a tenth of a second.
- If with and without look alike, it is timid: push it until it shows and only then bring it down a little.

**It is ruined** by using it for everything. If it is always there, it stops being dramatic.

## 6. Resist, go quiet, break

For a death or an ending. It is rhythm before it is effect:

| Moment | Second | What is seen |
|---|---|---|
| It resists | 0.04 · 0.42 · 0.72 | Three **uneven** jerks. Each one lifts it, drives it back and eats one more piece of it |
| It goes quiet | 1.0 to 1.58 | Everything darkens, and so does the sound. An extreme, held pose: head back, the body stretched by 25% |
| It breaks | 1.58 | Time at 0.05 for 0.13 real seconds; the shape is torn **to one side**; the lens opens by 9° |
| It falls | 1.58 to 1.86 | Fast and graceless; it is squashed by 28% against the ground; the camera drops 5 cm |
| It goes | 1.86 to 3.2 | The fire comes off it and rises bending the air. The embers fall, and fade on the ground |

- The silence is what gives it weight. Take it out and the rest looks like a firework.
- Stretching the model alone does not read: it needs a pose that justifies it.
- It is for an ending. An enemy that dies every ten seconds uses only "it breaks" and "it falls".

**It is ruined** if the ending explodes. What is heavy falls, and what is light rises.

## 7. Sparks

Sparks that jump **from the shape**, not from the centre: from all around the ring, from where it touched the ground. A single burst (`one_shot`, `explosiveness` 0.95), 100 to 200 of them, with uneven radial speed (1.5 to 6 m/s) and a lot of damping, dying in 0.7 s as they cool. Stretched the way they go.

If the hit came from one side, let more of them go to the other, and never in front of what has to be read.

**It is ruined** by more than that together: they are a white ball. Spread them out or lower their glow.

## 8. Camera and time

- **The lens tells the distance.** It closes by 4° while something comes at you and opens by 8° at once when you are safe (on a 75° lens). In 2D it is the camera's `zoom`: +7% and −13%.
- **The shake has a cause.** Strength squared, soft noise, 0.3 s. Something heavy falling should **lower** it, not stir it.
- **Time slows so that it registers**: 0.1 to 0.25 real seconds, only on the hit that matters. Slow the effect and whoever takes it (their animations and particles), as [godot-juicy](../godot-juicy/SKILL.md) says. `Engine.time_scale` slows the whole game: only with a single player, in an ending or in a hit you can count on your fingers. Come back with a curve, count in real time (`create_timer` has `ignore_time_scale`) and give it back to 1 in `_exit_tree()` too: if the scene changes halfway, the game stays in slow motion.
- **With animation in steps**, force a new pose on the frame of the hit (`step()` in RotoKit's `Rotoscope`), and let the freeze last two or more poses, or it is not seen.

For a hit that someone takes, the camera's numbers and its code are in [godot-impact-direction](../godot-impact-direction/recipes.md#2-the-camera).

**It is ruined** by all three at once on every hit. Keep the lens and time for the ones that matter.

## 9. Against something bright

Fire adds to what is behind it: the same one that is perfect at night is a white stain against lit mist. `room_for_light()` of [heat_air.gdshaderinc](code/heat_air.gdshaderinc) looks at the blurred screen behind and says how far to lower it, in a shader of your own. With a kit's node, lower its glow or its strength when what is behind it is bright.

**If the whole game is bright**, the glow has nowhere to go up to (in 2D it is also cut at white if `rendering/viewport/hdr_2d` is off). The contrast comes from elsewhere: stillness before, size, speed, a colour fuller than the rest, and a dark edge around what matters.

**It is ruined** by lowering everything. Lower the glow that is extra (the part that makes up for the distance); a burnt core is fine.

## 10. An attack that reads

| Phase | How long | What |
|---|---|---|
| Stalking | free | An uneven rhythm. No pose here looks like the attack's |
| **What is coming** | 0.5 s or more | A held pose that only exists before that attack, with a silhouette of its own |
| **Now** | 0.35 to 0.45 s before the hit | A whole-body gesture, always at the same distance from the hit. Clean: no flashes |
| Hit | 0.06 to 0.12 s | One or two poses. The whole show starts here |
| It stays | 0.2 s or more | The final pose held, saying it is over |

The rule (how much damage, how much a miss costs) is mechanic 9, "Telegraphed danger", of [godot-game-design](../godot-game-design/SKILL.md).

**It is ruined** if it can be dodged but sometimes misses by itself: the hit always lands, unless it is dodged in time. Try it with real keys and a reaction of 0.25 to 0.4 s, with players who walk, run, turn and look away, not only standing still.

## 11. Sound

The same three acts, for the ear. In a prize or a bell it is half the effect. It is the kit's: it has not been tried in a game yet.

- **Before:** something that grows or breathes in, short, and that is **cut** right before the hit. Lower the music and the ambience (a `Tween` on the volume of their bus), and bring them back afterwards, slowly.
- **On the hit:** a single dry attack, on the same frame as everything else. A low one is heavy; a high one shines. Adding three alike muddies them.
- **After:** the tail, which goes on alone even when the drawing is over. If the level ends, keep the `AudioStreamPlayer` out of the scene that leaves.
- If it repeats a lot, vary the pitch a little: `AudioStreamRandomizer`.

**It is ruined** if it comes late: a file with silence at the beginning is enough. Trim it.
