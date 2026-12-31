---
name: godot-game-design
description: >-
  Designs mechanics, loops and hooks that make a game fun: 20 proven mechanics (risk and reward,
  combo, perfect timing, pick one of three, synergy, counters, telegraphed attacks, instant retry,
  tension and release, hidden shortcut, systems that collide…) with their starting numbers, how each
  one gets ruined and how to build it in Godot. Use when defining the core loop, the loop of a PRD or
  a GDD, the pacing, the difficulty, the progression, the rewards or the price of losing; when
  something works but is boring, feels unfair or no one comes back to play; or when asked "what
  mechanic should I add?". Not the feel (godot-juicy) nor researching another game
  (godot-feature-research).
---

# Godot — designing mechanics, loops and hooks

Three files. Read the one you need:

| File | What it has | When |
|---|---|---|
| This one | Vocabulary, the 20 at a glance, what to use for each symptom, common rules | Always |
| [mechanics.md](mechanics.md) | The 20 in full: the rule, an example in numbers, how to build it, a request ready for the AI, a game that uses it, how it gets ruined, and how to design and test it in Godot | **Before proposing or implementing one.** Read its whole card |
| [loops.md](loops.md) | Anatomy of a loop, loops by scale, kinds of hook, feedback, recipes of several mechanics, clashes between them, which kit helps | When designing the core loop, or joining two or more mechanics |

The 20 mechanics, their numbers and the games they are seen in come from the series "Game Mechanics That Make Games Fun", by **@Aiazujeta**; the text is this kit's. The vocabulary, the symptoms, `loops.md` and the "Design", "In Godot" and "Testing it" blocks are an addition.

## 1. Vocabulary

| Concept | What it is | Where it shows best |
|---|---|---|
| **Mechanic** | A rule the player can use or suffer. Said with a verb: bank, dodge, choose | All |
| **Loop** | What repeats: signal → decision → action → response → prize or punishment → reason for another round | 3, 8, 14 |
| **Core loop** | The one that repeats the most per game. If it is not fun alone, nothing above it will save it | 3, 4, 9 |
| **Hook** | The reason for *another* round: greed, "almost", curiosity, mastery, authorship, relief | 2, 13, 16, 19 |
| **Decision** | Two good options and something lost by choosing. If one always wins, there is no decision | 1, 2, 5, 8 |
| **Stake** | What the player can lose right now. With no stake there is no tension | 2, 12 |
| **Readability** | The player sees the danger, the counter or the prize *before* acting | 1, 4, 7, 9 |
| **Perceived fairness** | On losing, they blame themselves and not the game | 9, 11, 13 |
| **Mastery** | The same content gives more because the player got better | 4, 16, 17 |
| **Progression** | The player or their character changes, and the old world looks different | 5, 6, 19 |
| **Authorship** | Every game belongs to whoever played it | 5, 6, 20 |
| **Emergence** | Simple rules that cross and give plays no one planned | 6, 20 |
| **Pacing** | Peaks and rests. Without rest nothing feels intense | 10, 18 |
| **Feedback** | Winning helps to win (amplifies) or losing helps to come back (corrects) | 3 and 6; 11 |
| **Scarcity** | There is not enough for everything, so what it is spent on matters | 8 |
| **Convergence** | Something forces the match to end | 12 |

## 2. In what order to design

1. **Read what is already decided**: `PRD.md` or the GDD, `FEATURES.md`, `VISUAL.md`. The fantasy and the no-goals rule over any mechanic of this list.
2. **Write the core loop in one line** with verbs: "I get close → wait for the warning → dodge → hit during the recovery → earn energy → decide whether to heal or attack".
3. **Look for the weak step** with the table of symptoms (§4) or the anatomy in [loops.md](loops.md).
4. **Propose two or three mechanics, not twenty.** For each: which step of the loop it fixes, which new decision it gives the player, what is removed or simplified in exchange, and what it clashes with. Say which one you recommend. **The user chooses.**
5. **One at a time** into the code, with its test scene. Two new mechanics together do not let you know which one worked.
6. **The numbers on the cards are starting points**, not truths: they go to `@export` or to their `.tres`, with a row in `docs/tuning.md`, and are tuned by playing.
7. **Test it as the card says** ("Testing it"). If it did not change what the player does, take it out.

## 3. The 20 at a glance

Scale: **moment** (up to a few seconds), **encounter** (up to a few minutes), **attempt** (a level, a run, a match), **game** (hours).

| # | Mechanic | The rule | Scale | Hook |
|---|---|---|---|---|
| 1 | Risk and reward | Danger pays better than safety | Encounter | Greed |
| 2 | Press your luck | Bank it, or stake it all on another step | Moment → encounter | Greed |
| 3 | The combo meter | A clock runs down and hitting refills it | Moment | Momentum |
| 4 | Perfect timing | One button is worth far more on the exact instant | Moment | Mastery |
| 5 | Pick one of three | Three good upgrades; one stays | Attempt | Authorship |
| 6 | Synergy | Two weak things together are an outrage | Attempt | Authorship |
| 7 | Hard counters | For everything strong there is something that beats it | Encounter | Mastery |
| 8 | One resource, two uses | A single reserve pays for two urgent needs | Moment → encounter | Decision |
| 9 | Telegraphed danger | Every attack is announced | Moment | Mastery |
| 10 | The power spike | Weak nearly always, unstoppable for a few seconds | Encounter | Relief |
| 11 | The comeback | Whoever is behind gets help | Attempt | Hope |
| 12 | The closing space | Safe ground keeps shrinking | Attempt | Tension |
| 13 | So close | On losing, show how much was left | Attempt | "Almost" |
| 14 | Instant retry | Playing again in less than a second | Attempt | "Almost" |
| 15 | The surprise reward | Nearly all small, a handful enormous | Encounter → game | Curiosity |
| 16 | Race your ghost | The rival is your best attempt | Attempt | Mastery |
| 17 | The hidden shortcut | A quicker path, for the curious | Attempt | Curiosity |
| 18 | Tension and release | After something intense, something calm | Attempt | Relief |
| 19 | Tools that open the world | Show somewhere out of reach; much later, the means | Game | Curiosity |
| 20 | Systems that collide | Simple rules that act on one another | All | Authorship |

## 4. By symptom

| What happens | Try | Why |
|---|---|---|
| Fighting is pressing the same button | 4, 7, 9 | They have to look and choose, not repeat |
| The player hides and waits | 3, 8, 12 | Going forward pays; waiting costs |
| Everyone plays the same | 5, 6, 20 | The game depends on what each one chose |
| "It killed me out of nowhere" | 9; 1c and 4 (the signal in sight) | The loss becomes their own fault. How the warning has to look: [recipe 10](../godot-vfx-direction/recipes.md#10-an-attack-that-reads) |
| They lose and close the game | 13, 14; 11 if there are rivals | They are back before getting angry, with something close |
| Halfway through they know who won | 11, 12 | There is always a chance and always an end |
| The hits are not felt: the enemy does not even notice | None: the rule is fine | Someone has to take them: [godot-impact-direction](../godot-impact-direction/SKILL.md) |
| Everything is intense and nothing lands | 18, 10 | The peak is felt because the rest is low |
| The rewards make no difference | 15, 5, 1 | They should change what people do, not just a number |
| Resources pile up | 8, 2 | Two uses, or something to lose |
| The world is walked once and that is it | 17, 19, 16 | Reasons to come back to the same place |
| It needs new content all the time | 20, 6, 16 | The rules and the player make the variety |
| Matches never end | 12 | The map closes them |

## 5. What the 20 have in common

- **First it is seen, then it is paid for.** The risk (1), the signal (4), the counter (7), the blow (9), the next zone (12), the hint (17), the locked place (19): all of it shows beforehand.
- **The normal way always works.** The safe route arrives (1), ordinary timing hits (4), a chest is never empty (15). The special is an extra.
- **It has to hurt or fall short.** The whole pot is lost (2), there is never enough for both (8), the other two upgrades leave (5).
- **It is earned by playing, not by waiting.** The combo (3) and the energy (8) rise by hitting.
- **What is rare stays rare.** The power spike (10) and the enormous prize (15) are worth it because they are hardly ever there.
- **It is celebrated.** A flash, a sound of its own, music that changes (3, 4, 10, 15). With `/add-juicy`, or with [godot-vfx-direction](../godot-vfx-direction/SKILL.md) if it is a whole moment (a power spike, a blow's warning).
- **Rules, not cases.** Tags and general rules (6, 20), never an `if` for each pair of objects.
- **The player is not lied to.** No fake "almost" (13), no secretly slowing whoever is winning (11), no selling the surprise for money (15). It shows, and they stop trusting.

## 6. In the studio's flow

- **`/create-prd`**: the core loop and the hooks come from here. One line per scale, with the template of [loops.md](loops.md) §8.
- **`/implement-feature`**: the `F<n>` names the mechanic, its decision and its "Testing it" criterion. The tech lead's prompt and the developer's carry the absolute path of [mechanics.md](mechanics.md) and the number of the card: a subagent does not see this chat.
- **`/research-feature`** ([godot-feature-research](../godot-feature-research/SKILL.md)): if the user says "like in Sekiro", card 4 gives the shape and the research gives that game's numbers.
- **Before writing it by hand**, look at [godot-kits](../godot-kits/SKILL.md). Which kit helps each mechanic: [loops.md](loops.md) §7.

## 7. What not to do

- Add mechanics to cover up a core loop that is not fun. Fix that one first.
- Propose one without saying which decision it adds and what it clashes with ([loops.md](loops.md) §6).
- Copy a card's numbers and take them as good without playing.
- Put in one that breaks the fantasy: a combo meter in a horror game where the player has to feel helpless.
- Paste a card's request as it is and skip the file tree and the user's OK.
