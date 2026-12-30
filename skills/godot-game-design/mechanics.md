# The 20 mechanics

The mechanics, their numbers and the games they are seen in come from the series "Game Mechanics That Make Games Fun", 20 slides by **@Aiazujeta**. The text is this kit's own.

Each card has two parts:

- **From the series:** the rule, an example in numbers, how to build it (a, b and c), a request ready for an AI, a game that uses it and how it gets ruined.
- **Added by the kit:** "Design" (which loop, which hook, what to watch), "In Godot" and "Testing it".

The numbers are starting points. In the game they live in an `@export` or in their `.tres`, with a row in `docs/tuning.md`.

Index: [1 Risk](#1-risk-and-reward) · [2 Luck](#2-press-your-luck) · [3 Combo](#3-the-combo-meter) · [4 Timing](#4-perfect-timing) · [5 One of three](#5-pick-one-of-three) · [6 Synergy](#6-synergy) · [7 Counters](#7-hard-counters) · [8 One resource](#8-one-resource-two-uses) · [9 Warning](#9-telegraphed-danger) · [10 Spike](#10-the-power-spike) · [11 Comeback](#11-the-comeback) · [12 Space](#12-the-closing-space) · [13 Close](#13-so-close) · [14 Retry](#14-instant-retry) · [15 Surprise](#15-the-surprise-reward) · [16 Ghost](#16-race-your-ghost) · [17 Shortcut](#17-the-hidden-shortcut) · [18 Tension](#18-tension-and-release) · [19 Tools](#19-tools-that-open-the-world) · [20 Systems](#20-systems-that-collide)

---

## 1. Risk and Reward

**The rule.** Going for the danger earns more than going around it. No one has to, and that is where the tension comes from: the fear is one they picked.

**In numbers.** Two routes that end at the same spot. The calm one goes around, takes longer and leaves 1 coin. The straight one crosses three clusters of spikes, is shorter and leaves 3.

**Building it**
- a) **The calm route is enough.** The level can be completed without touching the danger; it only takes longer.
- b) **Prize and danger share a spot.** With the coin away from the spikes, no one feels they earned it by daring.
- c) **In sight before deciding.** Both routes show from the fork. A blow no one could foresee is bad luck, not a risk.

**Asking for it.** "Next to each calm stretch, build a dangerous alternative: shorter, and with around 3 times the prize. From the spot where people decide, both the hazard and what it pays have to be in view."

**A game that uses it.** *Burnout*: driving on the wrong side of the road charges the turbo.

**How it gets ruined.** The danger pays too well, and the calm route is there for show.

**Design.** Scale: encounter. Hook: greed. The decision comes *before* going in (in 2 it repeats inside). The calm route costs time, never the game. Best of all is a prize that serves the next risk: in *Burnout* the turbo makes you faster, and faster is more dangerous. There the loop closes by itself.

**In Godot.** Knobs: `reward_ratio = 3.0` and the time of each route. From the point of choice the camera has to see the danger and the prize: take a capture standing there.

**Testing it.** Over several games both routes are used. If it is nearly always the same one, move the prize, not the danger.

---

## 2. Press Your Luck

**The rule.** The same question at each step: bank what is gathered, or stake the lot for a little extra.

**In numbers.** A pot that doubles: 10, 20, 40, 80, 160. If the next step goes wrong it drops to 0. The taller the pot, the stronger the pull to go on and the harder the fall.

**Building it**
- a) **The next step adds more than the one before.** When they are all equal, banking early is the answer.
- b) **Banking is close at hand.** A single press, with no forbidden places or moments.
- c) **A fall takes the whole pot.** With a consolation prize it stops being a wager.

**Asking for it.** "Split the score in two: at stake and safe. The first climbs faster and faster with each good move, and a button turns it into the second whenever the player wants. A blow before that leaves it at zero."

**A game that uses it.** *Tony Hawk's Pro Skater*: a chain of tricks is paid on a clean landing, and a fall wipes it.

**How it gets ruined.** The game banks by itself, without asking. The only decision there was is gone.

**Design.** Scale: from moment to encounter. Hook: greed. The same question repeats and weighs more each time, with no new content. If the pot doubles, going on pays as long as the chance of failing is under a half: the risk has to rise at each step too, or the answer is always "go on". Banking costs something small (a second standing still, cutting the streak) so that it is not done all the time.

**In Godot.** Two separate numbers, both in sight: the pot and what is banked. Signals `pot_changed`, `pot_banked`, `pot_lost`. Knobs: the growth per step (`2.0`) and how the risk rises.

**Testing it.** The player hesitates out loud. Watch how high they bank: if it is always the same height, the risk curve is wrong.

---

## 3. The Combo Meter

**The rule.** Standing still is expensive. There is a countdown, and only landing another blow recharges it.

**In numbers.** Four blows in a row take the multiplier from ×1 to ×4, and with each one the clock is back at its top. The fifth does not arrive: the clock touches zero and the chain is lost. Blows that were worth little alone turn into a run.

**Building it**
- a) **Little time.** 2 seconds as a first value; later it is fitted to the size of the level.
- b) **One blow, two effects.** It recharges the clock and, in that same instant, lifts the multiplier.
- c) **The run is seen and heard growing.** The number gets larger, the colour lights up, the sound gets sharper.

**Asking for it.** "Build a combo counter that lives for 2 seconds. A landed blow recharges it and lifts the multiplier; at zero it starts over. With each rung, the blow sounds a little sharper."

**A game that uses it.** *Devil May Cry*: the style rank wants different attacks to go up, and taking a blow brings it down.

**How it gets ruined.** Repeating the handiest attack is enough to hold it with no limit.

**Design.** Scale: moment. Hook: momentum. It pushes forward without saying so. The clock rules over the level: at 5 m/s, 2 seconds are 10 metres, and the next target has to be closer than that. Feedback that amplifies: it needs something that cuts it (the clock, taking a hit). In a rest (18), pay it out or freeze it.

**In Godot.** A one-shot `Timer`; `start()` on each hit restarts it. The pitch: `pitch_scale = pow(2.0, step / 12.0)` goes up a semitone per step (`step` as a `float`), with a cap. Against repetition: the same move twice in a row refills less.

**Testing it.** The player looks for the next target before being done with this one. Repeating a single attack does not hold the streak.

---

## 4. Perfect Timing

**The rule.** Pressing always does something. Pressing on the exact instant does far more.

**In numbers.** One action with five stretches in a row. Way too soon or way too late, zero. Near the moment, ordinary damage (1×). In the centre, a narrow band that deals 3×. It is one button in all five.

**Building it**
- a) **Ordinary is enough to play.** A newcomer gets ahead without finding the centre.
- b) **The centre band is narrow.** Between 80 and 120 ms as a first value, corrected by watching others play.
- c) **A perfect one is a party.** A burst of light, a sound that belongs to it and a prize that needs no reading.

**Asking for it.** "The main action has to recognise a perfect press, 100 ms wide: three times the effect, with a burst of light and a sound nothing else uses. Outside that band it goes on as it does now."

**A game that uses it.** *Sekiro*: stopping the sword at the instant of the clash breaks the rival's posture.

**How it gets ruined.** The signal cannot be told apart, by eye or by ear. Pressing on time turns into guessing.

**Design.** Scale: moment. Hook: mastery. It is the cheapest way to give an action a ceiling: a beginner and an expert use the same button. It goes hand in hand with 9: the enemy's warning is the signal. The prize can be something other than damage: opening a guard, slowing time, earning energy (8).

**In Godot.** 100 ms are 6 physics ticks at 60 per second. Centre the window on the instant of impact, not on the start of the animation. Knobs: `good_window`, `perfect_window = 0.1`, `perfect_multiplier = 3.0`. Flash, hit-stop and sound: `/add-juicy`.

**Testing it.** A beginner gets ahead without a single perfect. After a few minutes, perfects come more often.

---

## 5. Pick One of Three

**The rule.** Three tempting upgrades, and room for one. By the end no two games look alike.

**In numbers.** Three cards on the table: +20% speed, +1 damage, +1 coin per enemy. One is taken, and the other two do not come back.

**Building it**
- a) **Three, not five.** With many options people read when they could be playing.
- b) **They ask for another way of playing.** A new behaviour weighs more than a percentage.
- c) **The game waits.** The choosing is done with the action frozen, in no hurry.

**Asking for it.** "At the end of a level, freeze the game and offer three upgrades drawn by lot, of which one is taken. Look for each to invite a different style, and avoid a hand with all three of a kind."

**A game that uses it.** *Slay the Spire*: nearly all combats close by offering three cards.

**How it gets ruined.** There is one that suits any game. The other two are scenery.

**Design.** Scale: attempt. Hook: authorship. Take the shape of the example, not its content: its three cards are number bumps, and point b asks for behaviours. "Your bullets bounce" beats "+20%". It also works as a rest (18), and it is the way into synergy (6): every offer should hold something that combines with what they already have.

**In Godot.** Each upgrade is a `Resource` with its type, its tags and its weight. Draw without repeats using the match's `rng`, and draw again if all three are the same type. The interface goes with `process_mode = PROCESS_MODE_WHEN_PAUSED`. In multiplayer there is no pause: choose in a safe place.

**Testing it.** Write down what is offered and what is chosen. One that is chosen nearly every time it shows up is the sign that it is ruined.

---

## 6. Synergy

**The rule.** Two feeble pieces that do something outrageous when they cross. The player believes they found a hole in the rules.

**In numbers.** The oil deals 10 damage and the fire, 15. Added up that would be 25; one on top of the other they deal 80.

**Building it**
- a) **Tags on everything.** Fire, oil, coins, speed.
- b) **Effects look at tags, not at objects.** For example: extra fire damage against whatever is soaked in oil.
- c) **Some combinations have no brakes.** Those are the ones people tell afterwards.

**Asking for it.** "Put one or two tags on each upgrade, and have one in three, at the least, answer to the tags of the rest. Part of the effects multiplies; the others add."

**A game that uses it.** *Balatro*: there are jokers that put in points and jokers that multiply what is there. The mixture decides.

**How it gets ruined.** Whatever stands out is trimmed, until no combination surprises.

**Design.** Scale: attempt. Hook: authorship. In the example the combination gives more than three times the sum: it has to be plain to see. Mixing sums and multiplications makes the order matter, and what is still missing. The player has to discover it: suggest it in the text, do not announce it.

**In Godot.** `tags: Array[StringName]` in each upgrade's `Resource`, and effects that ask for the tag, never for another object by name. That way a new object combines with the old ones without touching code.

**Testing it.** Someone tells you their combination without being asked. Adding an object does not force you to edit another.

---

## 7. Hard Counters

**The rule.** No advantage works against all. There is always someone who cancels it, and that forces a change of plan.

**In numbers.** Three kinds in a ring. The quick one catches the shooter; the shooter punishes the bulky one without letting it arrive; the bulky one withstands the quick one. All three get their moment.

**Building it**
- a) **Three as a first set.** One win and one defeat per kind.
- b) **Known at a glance.** Outline and tint say who it is, with no sign.
- c) **In groups.** Against a single kind the answer is known; with two at once people have to think.

**Asking for it.** "Make three classes of enemy that beat each other in a ring, with outlines no one can mix up. Once introduced they come together, and one weapon is not enough for everything."

**A game that uses it.** *Pokémon*: water, fire and grass beat each other in a ring.

**How it gets ruined.** The advantage weighs so much that the result is known before the first blow.

**Design.** Scale: encounter. Hook: mastery. The decision is "who first, and with what". A counter is an advantage, not a lock: with the wrong tool you still win, at a higher price. Introduce each type alone once before mixing it.

**In Godot.** One single table of type against type, in a `Resource`: changing a number touches no enemy. Try the silhouettes in grey and from afar: if they cannot be told apart, colour is not enough.

**Testing it.** Facing a mixed group, the player changes target or weapon. With a single weapon it can be done, and it is hard.

---

## 8. One Resource, Two Uses

**The rule.** A single reserve pays for two emergencies.

**In numbers.** A half-full tank and two ways out: healing, to hold on a while longer, or a heavy blow, to be done with it now. What there is pays for one.

**Building it**
- a) **Two bars become one.** Recovered life and the heavy blow get along.
- b) **A little short.** Having enough for all of it has to be the exception.
- c) **Fighting charges it.** Landing blows does; standing still does not.

**Asking for it.** "A single energy bar for healing and for the specials. Landed blows charge it. Look for a cap and prices with which people normally have to choose."

**A game that uses it.** *Hollow Knight*: soul is gathered with the nail and goes into healing or into spells.

**How it gets ruined.** It recharges by itself as the clock goes by. The best move turns into hiding.

**Design.** Scale: from moment to encounter. Hook: the decision itself. It adds depth by *removing* a bar. As it is earned by hitting, a wounded player has to get close: the danger is also the cure. Using either of the two leaves you exposed for an instant (9 the other way around: the warning is yours).

**In Godot.** One component owns the energy, with its cap. Knobs: cap, gain per hit, cost of healing, cost of the special. Start with a cap slightly under the sum of the two costs.

**Testing it.** In the same fight, the player heals at times and attacks at others. Standing still refills nothing.

---

## 9. Telegraphed Danger

**The rule.** No blow comes unannounced. Whoever takes it knows what they did wrong, and comes back.

**In numbers.** An attack in three beats: **windup**, 0.6 s with the weapon up and an alert mark; **strike**, 0.1 s; **recovery**, 0.8 s with the weapon down. The first says "dodge"; the last, "hit back".

**Building it**
- a) **The announcement.** A pose that cannot be mistaken, around half a second long.
- b) **The blow itself, short.** It may be extremely fast: it was announced.
- c) **The gap.** While the enemy pulls itself together, the player acts.

**Asking for it.** "Break enemy attacks into announcement, blow and recovery. The announcement lasts some 0.6 s and has a pose and a sound no other attack uses; the blow is brief; during the recovery the enemy can be punished."

**A game that uses it.** *Punch-Out!!*: rivals betray themselves with a gesture right before they swing.

**How it gets ruined.** Two attacks share an announcement while the player is still learning both.

**Design.** Scale: moment. Hook: mastery. It is the base of fairness: without it no other fighting mechanic feels right. Read → dodge → hit is already a whole loop. The timing of the mistake is the key: once both attacks are learned, sharing a start is a valid difficulty. In a horror game the warning may be only sound, but it has to be there.

**In Godot.** Three states (`Windup`, `Strike`, `Recover`) with `/add-state-machine`. Knobs: `windup = 0.6`, `strike = 0.1`, `recover = 0.8`. The hitbox is on only in `Strike`. A pose and a sound of its own per attack; anticipation, in `godot-animation`.

**Testing it.** After taking a hit, the player can say what they saw. It is understood with the sound off, and looking elsewhere too.

---

## 10. The Power Spike

**The rule.** Prey nearly all the time. For a short while, the opposite.

**In numbers.** A nearly flat power curve, barely climbing, while they flee. In the middle, 10 seconds as the predator. Afterwards, fleeing once more. The jump looks enormous because all around it is so low.

**Building it**
- a) **It has to weigh first.** A long time being pursued gives the change its value.
- b) **The parts are swapped.** What was pursuing now flees.
- c) **It says it is ending.** A countdown, ahead of the last instant.

**Asking for it.** "An uncommon power that lasts 10 seconds. While it is on nothing stops the player and enemies flee. The music is another as it begins, and the final 3 seconds blink."

**A game that uses it.** *Pac-Man*: the large pellet turns the pursuit around.

**How it gets ruined.** It shows up so frequently that being strong is an everyday thing.

**Design.** Scale: encounter. Hook: relief. What thrills is the change of role, not the damage. It brings its own decision: save it or use it now. The last 3 seconds are another mechanic in hiding: one more enemy, or look for shelter? (2). If the game wants sustained fear, one per act is enough.

**In Godot.** A `Flee` state in the enemies, entered with a signal from the player. Knobs: `spike_duration = 10.0`, `warning_time = 3.0`, and how often it appears. The light and the music change on entering, not little by little.

**Testing it.** On activating it, the player changes direction and goes for the enemies. When it ends, they knew it was ending.

---

## 11. The Comeback

**The rule.** Whoever trails is given a hand, and no one writes the game off.

**In numbers.** In a race, the item box depends on the position: the one at the back gets a rocket; the third, a boost; the second, a shield; the one in front, a banana.

**Building it**
- a) **A number before anything else.** How much is missing: metres, points or lives.
- b) **The gift is the occasion.** Making something of it is still up to them.
- c) **It goes out as they close in.** With an even race there is no hand.

**Asking for it.** "How good an item is depends on how far the front runner is: the farther, the better. Have the advantage thin out as the gap narrows, and let no item be enough to win by itself."

**A game that uses it.** *Mario Kart* hands out its boxes like this: the strongest for the back, the banana for the front.

**How it gets ruined.** Whoever is in front is held back and no one shows why. It reads as the game's own trick.

**Design.** Scale: attempt. Hook: hope. It is feedback that corrects: the brake on 3 and 6. The help is an object that is seen and played, not a hidden number. In a single-player game the gap is measured against the game itself: little health, several deaths in the same place. For serious competition, let it be turned off.

**In Godot.** A `Curve` from gap to quality of the help: `help_curve.sample(gap / max_gap)`, at zero near the leader. With an `@export` it is drawn in the inspector. Over the network, the host does the draw.

**Testing it.** In games between even players, whoever leads at the halfway point does not always win. Someone who got the help and used it badly is still last.

---

## 12. The Closing Space

**The rule.** Safe ground gets smaller and smaller. Sooner or later they all meet.

**In numbers.** A 10-minute game with the zone in three sizes. In minute 1 there is map to spare, and they roam. By 5 there are encounters. By 10 not a corner is left. No one waits hidden for the rest to wipe each other out.

**Building it**
- a) **It begins large.** There is a while to roam and gather.
- b) **It is cut in jumps, and says so.** The coming cut is shown with time to spare.
- c) **It ends minimal.** The close is a fight on a single tile.

**Asking for it.** "A safe zone with five cuts. The coming one is drawn on the map 30 seconds ahead. Outside, life drains, and with each cut it drains quicker."

**A game that uses it.** *Fortnite*: the storm takes people scattered all over an island to a single clearing.

**How it gets ruined.** It shuts so suddenly that the zone does the killing, and not the rival.

**Design.** Scale: attempt. Hook: tension. It is convergence: it guarantees an end with no clock on the screen. It does not have to be a circle: night coming on, rising water, fire, the light going out, a creature taking over rooms. The steps give the rest (18); a continuous closing does not. It works for a single player too.

**In Godot.** An array of steps in a `Resource`: radius, wait, duration, damage. Knobs: 5 steps, `announce_time = 30.0`. Each new zone falls whole inside the previous one and on walkable ground.

**Testing it.** Most die to another player (or to an enemy), not to the zone. The length of a match varies little.

---

## 13. So Close

**The rule.** A defeat shows the distance that was left. That distance is the reason for the next attempt.

**In numbers.** The boss bar gets to 94%, with a mark where they fell and another at the goal. There was 6% left: it is hard not to go again.

**Building it**
- a) **A measure of advance.** Metres covered, the boss's life or seconds survived.
- b) **At the moment of defeat.** A bar and a mark; the rest distracts.
- c) **Next to their record.** Beating themselves is already a goal.

**Asking for it.** "On defeat, a single bar with three facts: how far this attempt went, the record, and the end. The button to go again sits right against it."

**A game that uses it.** *Cuphead*: the defeat screen draws how much of the boss was covered.

**How it gets ruined.** The "almost" is made up. People find out, and no bar is believed again.

**Design.** Scale: attempt. Hook: "almost". It turns the punishment into a concrete goal. It works with 30% as well, because of the mark of the best attempt: there is progress even with the goal far away. It always goes with 14; how the two live together is in [loops.md](loops.md) §6. If the game has no interface, the "almost" can be in the world: the door in sight from where you fell.

**In Godot.** One single source of progress between 0 and 1, which the level or the boss already works out. The interface only reads it. Save the best attempt with the game.

**Testing it.** After losing, the player tries again without looking at anything else. The bar matches what happened.

---

## 14. Instant Retry

**The rule.** Losing takes less than a second. That way, what is hard does not wear people out.

**In numbers.** A circuit with two stations, playing and failing. Something is learned from the first to the second; from the second to the first it takes less than 1 second, with no menu on the way. A shorter lap means more laps.

**Building it**
- a) **Nothing in between.** No menu, no loading, no "are you sure?".
- b) **Beside the spot where it went wrong.** What they already know how to do is not repeated.
- c) **Always identical.** The new attempt begins exactly like the one before.

**Asking for it.** "Dying and moving again has to take less than a second and one press. The scene stays loaded: what goes back to its initial value are the positions and the states."

**A game that uses it.** *Super Meat Boy*: the character is back at once, and that is why people put up with hundreds of deaths.

**How it gets ruined.** A long death, with its animation, that cannot be cut short.

**Design.** Scale: attempt. Hook: "almost". The loop is fail → learn → try: if failing teaches nothing (9), a quick restart only repeats the frustration. The harder the game, the shorter the lap. If death has to weigh (horror, story), charge for it with what is lost and not with seconds of waiting.

**In Godot.** Everything that changes knows how to go back to its initial state: a `resettable` group and `get_tree().call_group(&"resettable", &"reset")`. That includes the `Timer`s, the `Tween`s, live projectiles and the `rng`'s seed. Design it from the first slice: adding it late means touching everything.

**Testing it.** Measure from the death until they can move: under 1 second. Attempt 50 starts just like the first.

---

## 15. The Surprise Reward

**The rule.** The usual is little; now and then, an enormous amount. The charm is in not telling which one is coming.

**In numbers.** Five chests that look alike from outside. Four hold something modest; one, the prize that rescues the evening.

**Building it**
- a) **None of them empty.** Opening one to find nothing is only annoying.
- b) **The enormous one, uncommon.** About 1 in 20 as a first value.
- c) **A moment of suspense.** Some 2 seconds between opening and seeing.

**Asking for it.** "Chests with a modest prize nearly always and an enormous one in 5% of cases. The enormous one comes out at chest 30 at the latest. Opening has a brief unveiling."

**A game that uses it.** *Vampire Survivors*: there are chests with one upgrade, with three and with five.

**How it gets ruined.** The surprise is charged in real currency. That is betting with money.

**Design.** Scale: from encounter to game. Hook: curiosity. The guarantee avoids the bad streak: with 5%, around 23% of the time chest 30 is reached with no big prize. With the guarantee, the big prize comes every 16 chests on average. Surprise belongs in the prizes, never in the damage (9). If chests are opened very often, let the reveal be skipped.

**In Godot.** A counter of chests with no big prize, saved with the game, and the match's `rng`. Knobs: `jackpot_chance = 0.05`, `pity_after = 30`, `reveal_time = 2.0`. Over the network, the host draws.

**Testing it.** A test that opens thousands of chests: the rate comes out as expected and never goes past the cap. While playing, no one says "is that all?" about the small one.

---

## 16. Race Your Ghost

**The rule.** The rival is oneself on a good day: neither too strong nor too weak.

**In numbers.** Two are on the track: the best lap so far, transparent, and the current one, 0.4 s in front.

**Building it**
- a) **Keep the best one.** Position and rotation, with the time of each sample.
- b) **A ghost that is no bother.** It can be seen through and hits nothing.
- c) **The difference, at all times.** A single number: +0.4 s.

**Asking for it.** "Store the best lap with 20 samples a second of position and rotation, and show it on the next as a translucent figure that bumps into nothing. On screen, the seconds in front or behind."

**A game that uses it.** *Trackmania*: people start over dozens of times for a few hundredths against a ghost.

**How it gets ruined.** The one ghost on offer belongs to the fastest person on earth. For nearly everyone that is out of sight.

**Design.** Scale: attempt. Hook: mastery. Difficulty that adjusts itself, without touching a number. With 14 it makes the cheapest loop there is: one level alone gives hours. If you want rivals, offer the one just above. Outside racing: the trail of the last attempt, or where you fell.

**In Godot.** Samples at 20 Hz with their time, interpolated between two (`Transform3D.interpolate_with()`, or `lerp` and `lerp_angle` in 2D): without that it stutters. The gap is one of *time* at the same point of the route, not of distance: it takes a measure of progress, by checkpoints or with `Curve3D.get_closest_offset()`. The ghost is only the visual part, with no body.

**Testing it.** The ghost arrives in the same time as the recorded attempt. The player restarts as soon as they see they are behind.

---

## 17. The Hidden Shortcut

**The rule.** There is a better path, and no one says so. Whoever discovers it feels they outwitted the person who made the level.

**In numbers.** A route that climbs, drops and goes around, in plain sight, and a gap that cuts across it. Both leave from one spot and arrive at another in common.

**Building it**
- a) **A hint, and a modest one.** A coin out of place, a cracked wall, an opening.
- b) **Seeing it is not enough.** They also have to know how to cross it.
- c) **It pays.** If it saves little, no one passes it on.

**Asking for it.** "One secret path per level, suggested by a detail in the scenery. Crossing it demands dexterity, and it trims between 10 and 15% off the clock."

**A game that uses it.** *Super Mario Bros.*: whoever walks above the ceiling gets to the pipes that skip worlds.

**How it gets ruined.** It is buried so deep that not one person discovers it: wasted work.

**Design.** Scale: attempt. Hook: curiosity. It gives a reason to come back to a level already won, above all together with 16. The hint uses the game's own language: if cracks break in one place, they break everywhere. Finding one teaches to look for the rest: let the first be easy.

**In Godot.** Time both routes with the same character: `shortcut_saving` between 0.10 and 0.15. The hint has to be visible from the normal path: capture from there. The shortcut must not skip a save or a trigger the level needs.

**Testing it.** Out of several people, someone finds it with no help. Whoever finds it tells others.

---

## 18. Tension and Release

**The rule.** Intensity is measured against the calm beside it. With no pauses it is all the same.

**In numbers.** The tension of a level, drawn: a fight, a breather, a fiercer one, another breather and the boss. Three climbs, and the final one is the tallest.

**Building it**
- a) **The drawing comes first.** The curve is settled before the walls.
- b) **Pauses that are pauses.** No one attacks, the music comes down and there is something pretty to look at.
- c) **From low to tall.** A climb that does not top the one that went by feels like a slump.

**Asking for it.** "Level rhythm with climbs and pauses. Following a large fight, between 20 and 30 seconds free of enemies and with the music down. Difficulty grows from one climb to another."

**A game that uses it.** *Left 4 Dead*: an unseen director measures the pressure, lifts it, and then cuts it for a while.

**How it gets ruined.** Action with no cuts. Five minutes in, no one registers it.

**Design.** Scale: attempt. Hook: relief. It puts all the others in order: it decides *when* each one goes. Rest is where they choose (5), explore (17), see what is out of reach (19). In a horror game rest is frightening too, if the player learned that something comes after; but some of it has to be real.

**In Godot.** Two ways. By hand: zones (`Area3D` or `Area2D`) that turn peaks on and off. With a director: a tension number that rises with damage and nearby enemies, and past a cap stops the spawns for 20 to 30 seconds. Draw the curve in the `F<n>` before building.

**Testing it.** Record the tension of a play-through and compare it with the curve you drew. In the breather, the player lets go of the controller or looks around.

---

## 19. Tools That Open the World

**The rule.** First they see where they cannot go. Hours afterwards, the means turns up.

**In numbers.** In hour 1, a wall that is too tall with something on top. In hour 3, a hook to climb with. It is the same wall; the one who can now is the player.

**Building it**
- a) **Seen soon.** Without the memory there is no promise.
- b) **More of a tool than a key.** Using it far from that door is a pleasure as well.
- c) **The return, quickly.** The route crosses that place again as soon as they have it.

**Asking for it.** "Three places in view and out of reach. Further on, a single movement tool gets people to all of them, and it is good for playing anywhere else too."

**A game that uses it.** *Metroid*: with the Morph Ball, Samus rolls up and goes into ducts that used to be scenery.

**How it gets ruined.** It opens one door and lies forgotten in the inventory.

**Design.** Scale: game. Hook: curiosity. It is the longest loop: see → remember → get → come back. It reuses the map, so the content yields double. The locked place has to *look* different from scenery and promise something. The rule for the tool: a new verb (climb, shrink, hang) and at least one use in fighting or in movement.

**In Godot.** The tool is a component or a state added to the character, not an `if has_hook` at every door: the wall is just a tall wall. The map of zones and what opens them, as a graph: it serves to check that no one gets locked in.

**Testing it.** On getting it, the player names a place they want to go back to. They use it in the first minutes without being asked.

---

## 20. Systems That Collide

**The rule.** Few rules, and they touch. The rest is invented by whoever plays.

**In numbers.** Four pieces: fire, grass, wind and player. The **fire** consumes the **grass**, the grass conceals the **player**, the player glides with the **wind** and the wind carries the fire. With those four there are already a dozen situations.

**Building it**
- a) **Laws, not cases.** If fire consumes grass, it does so in the whole game, with no exceptions.
- b) **Nothing loose.** Whatever is added affects two things that were already there, or more.
- c) **Tricks stay.** If it is entertaining and spoils no one's game, it is not a bug.

**Asking for it.** "Laws that hold for everything, player and enemies included: fire lights grass, wind takes it farther and water extinguishes it."

**A game that uses it.** *Breath of the Wild*: grass on fire makes a current that lifts the paraglider.

**How it gets ruined.** Any way out that was not foreseen is shut off.

**Design.** Scale: all. Hook: authorship. It is the one that gives the most play per written rule, and the hardest to test. Start with three or four elements and draw the arrows: whatever does not touch two others is not needed. The rule holds for the player too: if fire does not burn them, it is not a rule. Unlike 6, what combines here are things of the *world*, not of your list of upgrades.

**In Godot.** One component per property (`Flammable`, `Wettable`) that is added to any scene, and a table of reactions in a `Resource`: what plus what gives what. Never an `if` per pair of objects. Put caps on what spreads: cells per second, fires at once.

**Testing it.** Someone solves something in a way you did not plan, and the game accepts it. A new object with `Flammable` burns without one more line.
