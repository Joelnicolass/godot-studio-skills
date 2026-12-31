# Direction skills: what they are and how to write another

A **kit** skill (`godot-*-kit`) explains an addon. A **direction** skill (`godot-*-direction`) keeps **judgement**: how something is directed so that it is felt, which numbers to start from, and what was already tried and did not work. It comes out of a real game, not out of an idea.

The list of the ones there are lives in a single place: [godot-kits](../skills/godot-kits/SKILL.md), §7.

## Is a new one needed?

| What you learnt | Where it goes |
|---|---|
| Another number for something already there | Into that recipe's range |
| Another moment of the same subject | One more recipe in the `recipes.md` of the one that exists |
| A recipe that already has numbers, discards and code of its own | It is split into a skill; the old one names it and keeps what is general |
| Something that did not work | A row in its `discarded.md` |
| Code that two games already use, or that grew | Into a kit; the recipe names it |
| How **something else** is felt, and no skill answers it | A new skill |

A new one takes all three: **one question** that no other answers ("how does this whole moment feel?"), **one approved case** in a game, and **five discarded ideas** with their reason. With less it is a recipe, or it is still too early.

## Getting it out of a game

1. **Gather what whoever directs said**: what they approved, with its values, and what they turned down, with the reason. It is in the non-goals of `VISUAL.md`, in `docs/tuning.md` and in the session's notes. What was turned down is worth more than what was approved.
2. **Separate what holds in any game.** Ask of each line whether it would hold in a cheerful 2D game. If not, it belongs to the example: say what kind of game it is for, or take it out.
3. **Write it** with the template below.
4. **Try it with someone who did not see the game**: a new agent, with an ordinary request for a very different game. What it had to guess is what is missing.
5. **Say what was not tried**, in "Where it comes from".

**The repo is public.** The name of a game that is not out, its pictures and anyone's words go in only with their owner's OK, asked for before the first push. With that OK they go in `examples/<game>.md`, apart: the rest of the skill has to be understood without it.

## The folder

```
skills/godot-<subject>-direction/
├── SKILL.md          # the direction: idea, rules, method, symptoms
├── recipes.md        # each piece: what for, numbers, "It is ruined"
├── discarded.md      # what was tried and did not work, and what went in instead
├── code/             # optional: to copy into the game, in English
└── examples/         # optional: one file per game, with its owner's OK
```

- The name, in English and ending in `-direction`. The files are called the same in all of them.
- `SKILL.md`, short: it is read whole every time. Whatever is long goes to `recipes.md`.
- The code, the same in `main` and in `release/spanish`; the text, translated.
- The code does not repeat a kit: it uses it, or names it.

## Template of SKILL.md

These seven sections, in this order:

```markdown
---
name: godot-<subject>-direction
description: >-
  <In the first 60 letters, what you get and the words people ask for it with: some lists show
  only that.> <What it has.> Use <when designing…; when they ask for…; if something looks…>.
  <What it is not, and which skill does that.>
---

# Godot — directing <subject>

<The idea in two lines.>

| File | When |

## 1. The idea             The structure that orders everything (here, the three acts), with numbers, and why it works
## 2. Rules                Seven to ten. Each one can be seen to be broken: no "make it pretty"
## 3. The method           The card shown before building; what to look at; in which order it is built and how it is tried
## 4. By what they tell you    What people say | what it usually is | what to try
## 5. Done when            What can be checked without arguing about taste
## 6. With the other skills    Question | who answers it. This one's, first
## 7. Where it comes from  What kind of game, what was tried there, what the kit added, what was not tried
```

A recipe: what for, a table or a list with starting numbers, and an **It is ruined** line.

## So they do not step on each other

- Each skill answers **one** question, the first row of its §6. If two answer the same one, they are one.
- The neighbours it names in its §6 name it back. A border written on one side only is not seen by whoever comes in through the other.
- A number has one owner. If another skill needs it, it links to the recipe.

## Registering it

In both branches:

1. `skills/godot-kits/SKILL.md`, §7: its row.
2. The neighbour skills and the command people come in through (`/add-juicy`, `/implement-feature`).
3. `install.sh` (the list of skills and the summary at the end), `uninstall.sh` and the tree of `README.md`.
4. `python3 tools/check_kits.py`: that it can be found, that it has its files, and that its neighbours name it.
5. `python3 tools/check_skill_code.py --draw`, if it brings code: that it loads in an empty project. What can be checked of it goes to `tools/skill_code/check.gd`.
