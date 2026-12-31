---
name: godot-impact-direction
description: >-
  Make a hit felt in the body: the enemy does not notice, there is no weight or impact, the weapon
  goes right through. It directs the instant of the blow: what the light, the body that takes it, the
  camera, the hands and time do on that frame, with times measured frame by frame in three games and
  3D code to copy (the body's reaction on top of any animation, a burst that cuts the enemy out
  against the light, a camera that goes with the hit, screen edges that are dragged). Use for melee
  combat, a parry, a wound, a close shot, burning someone with light, hit reaction, hit stop, hit
  feel, "like in Silent Hill 2", "like in The Last of Us" or "like Alan Wake 2's flashlight".
  Directing the whole moment (a death, a capture, a power, an attack's warning) is
  godot-vfx-direction; loose shakes and particles, godot-juicy.
---

# Godot — directing a hit

A hit convinces when **five things take it on the same frame**, and then each goes back at its own pace: whoever takes it, the camera, time, the hands and the light. Without someone who takes it there is no hit, however many sparks there are.

| File | When |
|---|---|
| This one | Always: the idea, the rules, the method |
| [recipes.md](recipes.md) | When building it: each part, its starting numbers and how it is ruined |
| [discarded.md](discarded.md) | **Before proposing anything**: what was already tried and did not work, and what went in instead |
| [code/](code/) | To copy into the game, 3D: [hit_recoil.gd](code/hit_recoil.gd), [hit_camera.gd](code/hit_camera.gd), [hit_burst.gd](code/hit_burst.gd) with [its](code/hit_burst_front.gdshader) [shaders](code/hit_burst_behind.gdshader), [struck_screen.gdshader](code/struck_screen.gdshader) |

This skill is the second act of [godot-vfx-direction](../godot-vfx-direction/SKILL.md) (anticipate, **hit**, settle), in detail and for a body that takes it.

It was played in first person. In third person, or with two people on the same screen, read [recipe 8](recipes.md#8-in-third-person-or-with-two-on-the-screen) too: the feet, the freeze and the camera change. In 2D the idea and the rules hold, not the code.

## 1. The idea

Three third-person games, looked at one thirtieth of a second at a time. The angles are estimated by eye (±3°).

| | Silent Hill 2 (2024), melee | The Last of Us 2, melee | Alan Wake 2, the flashlight at full |
|---|---|---|---|
| Contact | The weapon sticks for 1 or 2 frames | Both bodies locked for 0.1 to 0.2 s | A burnt white jet comes out of the exact point, for 0.7 to 1 s |
| Whoever takes it | Folds and turns in 0.1 s; still folded for 0.4 to 0.5 s | Thrown almost 1 m in 0.1 s, and stays folded | Left as a black silhouette against their own burst |
| Camera | Leans 8 to 15° **with** the hit, in 0.15 s, and comes back slowly | Turns 10 to 15° with the hit and leans about 6° | Leans 4 to 5° and comes back in 0.6 s |
| The rest | Nothing | Nothing | Everything goes dark; the edges are dragged outwards |

They agree on two things that are nearly always done wrong:

- **The body does not bounce.** It goes, **it stays** and it pulls itself together slowly. A spring reads as rubber.
- **The camera does not vibrate: it goes along.** It moves to where the hit went and comes back little by little. The vibration is seasoning.

And they differ in one: **light belongs to what hits with light.** A pipe or a fist convinces without a single flash; the burst, the edges and the dark are for something that burns, or for a power.

## 2. Rules

1. **Everything on frame 0.** The parts that this hit has change on the same frame. One that comes two frames late is another effect.
2. **The body is in charge.** It is built first and on its own. If with the light and the camera off you cannot tell where they were hit, there is not enough body.
3. **It goes, it stays, it comes back.** Half a second later it is still folded. Coming back, it does not go past.
4. **The camera goes to the side of the hit**, and does not touch the aim.
5. **The light goes behind the body and cuts it out.** Put on the wound it is a stain that covers just what has to be seen.
6. **The rest goes down.** The enemy's own glow at 15% while it lasts. White hits because of how dark the rest was left.
7. **Each hit of a series is stronger than the one before:** `strength` 0.5 on the first, 1 on the last.
8. **In full, only for hits you can count on your fingers.** One that is thrown all the time, like a jab, always goes with `strength` 0, even in a series: what is left is the body, a nudge of the camera and a few sparks.
9. **The game decides, this listens.** The game emits the hit with its damage; the effect does not delay it, does not take control away from anyone and does not swallow a click.
10. **It harms no one.** The limit of flashes per second and the options to turn them down are rule 10 of [godot-vfx-direction](../godot-vfx-direction/SKILL.md). With everything off, the body alone is enough to understand the hit.

## 3. The method

1. **A video next to it.** Choose the hit you want to get to and watch it frame by frame. Write what happens on each one before touching a number.
2. **The card** of [godot-vfx-direction](../godot-vfx-direction/SKILL.md) (§3), with its «Hits» opened into the five parts: which ones this hit has and which it does not. With it, the file tree (`[+]` / `[~]` / `[-]`) and the OK of whoever directs the game.
3. **Build in this order**, and stop when adding a part no longer changes what is felt: body, camera, time, hands, and the light with its edges.
4. **A sheet of captures** of your own hit on frames −1, 0, 1, 2, 3, 5, 8, 13, 24 and 34 (at 60 per second), at the same size as the reference.
5. **Numbers as well as pictures**, on each of those frames: the lens, how far it moved, how much it leans, and centimetres of head and chest. The turn is measured by the axis that goes from shoulder to shoulder, not by the front: with the body folded the front points at the floor, and the number lies.
6. **On every enemy, up close and far away.** What works at 1 m may not be seen at 4.
7. **With time really slowed down**, not only at normal speed: that is where half of the hits break ([Time](recipes.md#3-time)).
8. **Playing, with a real mouse and keys.** Count how many clicks it answered: a pretty hit that swallows the input is worse than a plain one.
9. **The first one, cold.** A burst that was never drawn makes the game hitch: put it on the list of [WarmupKit](../godot-warmup-kit/SKILL.md).

## 4. By what they tell you

| They say | It is usually | Try |
|---|---|---|
| "The enemy does not notice" | The body moves less than 10 cm, or takes too long | Measure the chest frame by frame: 30 to 45 cm in a tenth of a second, about 15 for a jab. If it is 0, look at the names of the bones |
| "There is no camera effect" | It was spent on the frame that slowed time down, or something overwrites the lens | [Time](recipes.md#3-time); [The camera](recipes.md#2-the-camera) |
| "It is a white stain" | The burst on the wound, or a lot of energy | Take it behind the body and lower the energy |
| "It spins like a top" | A turn on the vertical axis, or a clawing animation that has one | `turns` at 0. In an attack of its own, turn the body the opposite way from the chest |
| "It looks like rubber" | It comes back with a spring | Let it stay folded and come back without going past |
| "It skates", "it floats" | In third person the feet are seen | [Recipe 8](recipes.md#8-in-third-person-or-with-two-on-the-screen) |
| "The second hit does nothing" | It lands with the body still folded | Less `strength`: a light one comes back sooner |
| "From far away you cannot see it" | Sizes in metres, or the hands cover it | A size that follows the distance; the hands from below |
| "It makes me sick", "it is tiring" | The whole camera on every small hit | Rule 8, and `amount` of `HitCamera` in the options |

## 5. Done when

- On frame 0 every part on the card changed, and each can be pointed at on the sheet.
- On frame 5 (at 60 per second) the whole body reads; if there is a burst, in black against the light.
- A strong one is still folded at 0.4 s, and at two seconds it is back with nothing in the air. One that repeats came back before the next.
- The numbers come out the same with time slowed down as at normal speed.
- Whoever plays did not lose a click, and the aim landed where they were pointing.
- The cost is measured in the worst case, with the enemy on top of the player.

## 6. With the other skills

| Question | Who answers |
|---|---|
| What happens in the instant when a hit touches a body? | This one |
| How does the whole moment feel: the warning, the ending, what is left? | [godot-vfx-direction](../godot-vfx-direction/SKILL.md) |
| How do I make a shake, a freeze, a burst of sparks? | [godot-juicy](../godot-juicy/SKILL.md): the loose pieces |
| How is the attack animated, or a reaction made by hand? | [godot-animation](../godot-animation/SKILL.md) |
| How much damage, how long is the parry window, is it fair? | [godot-game-design](../godot-game-design/SKILL.md) |

The slash seen in the air is StrokeKit; the blood, SpillKit; a body left burning, FireKit; a soft part that wobbles, JiggleKit ([godot-kits](../godot-kits/SKILL.md)).

Over a network each machine draws its own when the hit reaches it, and time is not slowed down for everyone ([Time](recipes.md#3-time)).

## 7. Where it comes from

From a first-person horror game, 3D, Forward+, at night, with nine enemies and slow motion on the hit: that is where the parts, the numbers and what was discarded were played. On a 2024 laptop, with the enemy on top of the player, all of it together added about 3 ms per frame while it lasts. The table in §1 comes from watching public videos: [Silent Hill 2](https://www.youtube.com/watch?v=kQaMSxE1Fwc), [The Last of Us 2](https://www.youtube.com/watch?v=aRjSiwbZVLw) and [Alan Wake 2](https://www.youtube.com/watch?v=TKS-Hk5LWYc).

The code was reworked to serve any game and tried in an empty project, with a skeleton made of boxes, in Forward+ and in Compatibility: at normal speed, slowing time down on the very frame of the hit, with time stopped, from the front, the side and behind, and three hits in a second. For a third-person fighting game it was tried by measuring, without seeing it: that is where recipe 8 comes from.

Not played: third person, a hit from behind, two on the same screen, a bright game, the web, a phone and the sound.
