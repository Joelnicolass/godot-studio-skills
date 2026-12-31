---
name: godot-vfx-direction
description: >-
  Effects with weight: a death, a power, a capture or an ending that now looks flat, linear, dull or
  cheap. Direction and recipes for a strong moment, 2D or 3D: how it is anticipated, how it hits and
  how it settles, with starting times and curves, what was already tried and did not work, and code to
  copy (something that snaps shut, hot air that splits the colours, a dramatic LUT). Use when
  designing a VFX, an enemy's death, an attack that has to be read, an apparition or an ending; when
  they ask for more impact, drama, anticipation, distortion or "make the power felt"; and if an effect
  looks like interface, like a shake for no reason or like a generic explosion. A hit
  that is not felt in the body is godot-impact-direction; the loose pieces (shake, particles),
  godot-juicy; the body that moves, godot-animation; the rule, godot-game-design.
---

# Godot — directing an effect

A strong effect is not a bigger particle: it is a **one-second scene**, with someone who gets ready, someone who hits and what is left. This skill says how to direct it and which pieces it is built with.

| File | When |
|---|---|
| This one | Always: the idea, the rules, the method |
| [recipes.md](recipes.md) | When building it: each piece, its starting numbers and how it is ruined |
| [discarded.md](discarded.md) | **Before proposing anything**: what was already tried and did not work, and what went in instead |
| [code/](code/) | To copy into the game: [snap_shut.gd](code/snap_shut.gd), [heat_tongues.gd](code/heat_tongues.gd), [heat_air.gdshaderinc](code/heat_air.gdshaderinc), [over_ground.gdshaderinc](code/over_ground.gdshaderinc), [dramatic_lut.py](code/dramatic_lut.py) |

What is copied from here is the structure and the times. The palette and the pieces come from each game.

## 1. The three acts

| Act | What happens | How long | How it moves |
|---|---|---|---|
| **Anticipate** | It goes the other way: it opens before it closes, shrinks before it jumps, goes quiet before it breaks | 0.15 to 0.2 s if the player does it, up to 0.3 if it also ends a level; 0.5 s or more if it is an enemy and has to be read; up to 0.6 s of silence before an ending | Starts fast and slows down, like drawing breath |
| **Hit** | Everything strong on the **same frame**: glow, sparks, distortion, colour, shake, sound, and the reaction of whoever takes it | 0.1 to 0.15 s of travel, and an instant | Faster and faster to the end (cubed). It never arrives braking |
| **Settle** | It goes barely past, trembles and stays as it ended. What came loose goes its own way: it rises, falls, cools down | 0.6 to 1.5 s | Each thing fades at its own pace; nothing is cut or begins again |

If something feels weak, an act is nearly always missing. The most forgotten ones are the first and the last.

- **Strength is contrast.** A blow is felt because of how still everything was before. Raising the intensity without lowering what is around it is tiring and does not hit. In a dark game the stillness is a moment in the dark; in a bright one, let what was moving stop (the grass, the music, the particles).
- **Linear is cheap.** At an even speed the eye sees a property changing value, not a thing with mass. Gathering itself, speeding up, going past and coming back: that is mass.
- **An instant, not a sum.** If the glow comes a little before the spark and the spark before the shake, they are three small effects. On the same frame they are one enormous one.
- **Someone takes it.** The enemy writhes, the floor lights up, the mist catches fire, the camera feels it. With no reaction it reads as interface pasted on top.

## 2. Rules

1. **The same pieces in the whole game.** Choose four to six (for example: a thread of fire, embers, air that bends, ground that is tinted), write them in `VISUAL.md` and build every effect with them. One made of new pieces is out of tune even if it is pretty.
2. **Stuck to the thing, not to the screen.** The distortion and the fire come out of a body, have its shape and follow it. Several small uneven sources; never a perfect circle, wave or ring that gives the technique away.
3. **Let it burn out, but let it read.** A core gone white gives power; if the game has no such whites, the most its own glow gets to. What cannot be lost is the silhouette of what matters. Against something bright the glow holds back on its own ([Against something bright](recipes.md#9-against-something-bright)).
4. **The warning is clean.** When the player has to react there are no flashes, no strong distortion and no change of colour: a flash hides any change that happens at the same time. The show goes with the hit and after it.
5. **What is coming and when are two signals.** A held pose says *what*; a whole-body gesture says *now*, always at the same distance from the hit (0.35 to 0.45 s). With less than 0.3 s hardly anyone gets to react.
6. **The button answers at once.** The anticipation of something the player does never delays the answer: on the frame they press, something already moves, sounds or glows. What waits is the hit.
7. **To one side only.** What is torn off is torn off to one side; what burns, rises; what is heavy, falls. Sparks may come from all around, but unevenly: what goes out evenly every way reads as a generic explosion.
8. **The colour can act too.** A grade that changes on the hit, at once, and comes back slowly. It does not always add: show it with and without before keeping it ([Dramatic LUT](recipes.md#5-dramatic-lut)).
9. **Nothing is orphaned.** What bends the air goes out with the fire that causes it. A stain of colour floating alone half a second later ruins everything before it.
10. **It neither takes control away from the player nor harms them.** Not the camera, nor time slowed for longer than it needs (0.1 to 0.25 s). If the moment ends a level, it is the game that takes control away, not the effect (§6). Shake, distortion and lens widening each have an option to turn them down: they make people sick. Never more than three flashes of the screen in a second: they can cause a seizure ([W3C](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html)).

## 3. The method

1. **Write the card** before touching a node, and show it to whoever directs the game:

   ```
   Moment:      what happens and what the player has to feel
   Anticipates: what goes the other way · how many seconds
   Hits:        what happens on that single frame · who takes it and how they react
   Settles:     what goes past and trembles · what comes loose and where it goes · how soon each thing fades
   Sounds:      what grows before · what goes quiet · what hits · what stays
   Pieces:      which of the ones the game already uses
   Reads:       what cannot end up covered
   ```

2. **Look at what is already made**: the game's approved effects, and the kits ([godot-kits](../godot-kits/SKILL.md)). Fire, FireKit; a screen that bends and a LUT, FilterKit; blur and shockwaves, PostKit; slashes and strokes, StrokeKit. With the card approved, the file tree (`[+]` / `[~]` / `[-]`) and its OK, as in any cut.
3. **Build the movement first, in grey**: what hits, who takes it, and a dry test sound on the hit. If it does not hit with plain shapes and the curves in place, fire will not save it.
4. **Add one piece at a time**, in this order: light on the surroundings, fire or material, copies, sparks, distortion, colour, and camera and time last. Stop when adding one more no longer changes what is felt.
5. **Look at it frame by frame**, not live and not in a single picture. Take 12 to 20 captures, closer together around the hit, and put them on one sheet with the previous effect beside them. That is where the linear stretch, the stain that stayed and the burnt frame show. Then, one pass at normal speed. **And not only the hit:** write down how much of the screen it takes, in degrees or in heights, from when it appears until it is gone. What grows back shows there, not in the pictures of the hit.
6. **Try it in the worst place**: against the brightest background, from afar, from very close, moving the camera.
7. **Show with and without** whatever is in doubt, the same frame. Choosing between two pictures is easy; judging one is not.
8. **What they turned down is written** in the non-goals of `VISUAL.md`, with the reason. It is what helps most in the next effect.

Every number goes in an `@export` grouped by act (anticipation, hit, what stays), with its row in `docs/tuning.md`: that way it is tuned by playing. A `SnapShut` already has its own grouped: it goes in a group of times, above the others.

## 4. By what they tell you

| They say | It usually is | Try |
|---|---|---|
| "It has no weight" | There is no silence and no reaction | A breath in the dark before; let them step back, fall, sink the camera. If it is a hit on someone, [godot-impact-direction](../godot-impact-direction/SKILL.md) |
| "It is linear", "very flat" | No gathering, or it brakes as it arrives | [Snapping shut](recipes.md#1-snapping-shut) |
| "It is dull" | The core does not get to burn, or the mist eats it from afar | Raise the centre, not everything; make up for the distance |
| "It looks like interface", "out of place" | It lights nothing, nothing covers it, it is always the same | Let it light floor and mist, sink behind things, show only when it is useful |
| "It looks cheap" | The shape of the technique shows: a circle, a square, a sheet | Break it into several uneven sources stuck to the body |
| "It gets big again" | The rebound is large, it comes back, or it grows because it gets closer | [Only once, and with a limit](recipes.md#1-snapping-shut) |
| "It is cut against the floor" | It is half buried and the ground hides it in a straight line | [Half buried](recipes.md#3-fire-that-frays) |
| "It is just a shake" | Random movement with no cause | Take it out, or give it a direction: which way it hit |
| "It is in slow motion" | Even times | Half the time for the travel, twice as much for the pauses |
| "It is too much" | Two effects compete for the same instant | Take one out. Nearly always the one that explodes |
| "I could not tell what happened" | The flash hid the signal | Rule 4: clean the warning, move the show to the hit |

## 5. Done when

- You can point at where each act begins on the sheet of captures.
- Everything strong lands on the same frame, and someone or something in the world reacts on that frame.
- Two seconds after the hit nothing is left in the air. What fell may finish fading on the ground.
- What closed or went out does not grow or appear again in what is left of the moment.
- Against the brightest background the silhouette still reads.
- Next to the game's other effects it looks like one of the family.
- The cost is measured: milliseconds per frame with and without the effect, at the worst moment and on the weakest machine.
- With shake, distortion and flashes turned off in the options, the moment is still understood.

## 6. With the other skills

| Question | Who answers it |
|---|---|
| How does this whole moment feel? | This one |
| What happens in the instant when a hit touches a body? | [godot-impact-direction](../godot-impact-direction/SKILL.md): the second act, in detail |
| How do I make a shake, a freeze, a burst of particles? | [godot-juicy](../godot-juicy/SKILL.md): the loose pieces. A button or a coin needs no card |
| How does the body of whoever attacks or takes it move? | [godot-animation](../godot-animation/SKILL.md) |
| Does the mechanic warn well, is it fair, does it pay? | [godot-game-design](../godot-game-design/SKILL.md) |

The events (`hit`, `died`) are emitted by the game. The effect only listens and never decides rules. If something comes after (the level ends, a sign appears), the effect says it is over with a signal (`settled`) and the game decides what follows, with a time limit in case it never comes. In multiplayer each machine draws its own when the event reaches it.

## 7. Where it comes from

From a first-person horror game, 3D, in Forward+, nearly all of it at night: that is where the times, the recipes and the discarded ideas were tried, by playing. What did not stay in that game is said in its recipe: the dramatic LUT. The kit's own are the rules of the button (6) and of the flashes per second (10), the recipe for sound, and what is said for 2D and for a bright game.

It was tried once in a cheerful 2D game, measured frame by frame and without seeing it: the acts, the single frame and the discarded ideas were useful; the measures and the light had to be redone. Not tried: one seen from above, a phone, the web.
