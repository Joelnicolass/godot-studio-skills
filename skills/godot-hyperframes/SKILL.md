---
name: godot-hyperframes
description: >-
  Makes the trailer or video of a Godot 4 game: records the shots with Movie
  Maker, frame by frame and without stutter, and edits them with titles, cuts
  and music in HyperFrames (HTML to MP4). Use when the user wants a trailer, a
  teaser, a video for the store or social media, to record the game, or names
  HyperFrames. Not for cutscenes inside the game. Ask before installing.
---

# Godot — trailer (Movie Maker and HyperFrames)

Two steps. Godot **records** the shots; [HyperFrames](https://github.com/heygen-com/hyperframes) (Apache-2.0) **edits** them from HTML and outputs an MP4. A cutscene that runs inside the game goes with `AnimationPlayer`: [godot-animation](../godot-animation/SKILL.md).

## Before

1. Ask what it is for (store, social media, festival), how long it is, the format (16:9 or vertical) and whether there is **licensed** music.
2. Write the shot list and get the OK: what is seen, how many seconds, what text. The game has to appear in the first few seconds.
3. HyperFrames needs Node 22.19 or newer and FFmpeg. Without OK to install it, hand over the recorded shots to be edited in another program.

## 1. Record the shots

One scene per shot (`res://trailer/shot_1.tscn`): the camera, the action and no debug HUD. Movie Maker records frame by frame: the video comes out smooth even if the scene runs slowly.

```bash
mkdir -p trailer_out
godot --path . --write-movie trailer_out/shot_1.ogv --fixed-fps 60 --resolution 1920x1080 --quit-after 300 res://trailer/shot_1.tscn
```

- **The output folder has to exist.** If it does not, Godot 4.8 crashes instead of telling you.
- The path is relative to the project. Add `trailer_out/` to `.gitignore`, and an empty `.gdignore` inside it so Godot does not import it.
- `--quit-after` counts frames: 300 at 60 per second are 5 seconds. Or have the scene call `get_tree().quit()`.
- `.ogv` is the recommended format. `.avi` is much heavier. Both carry the sound.
- The window cannot be larger than the screen. For 4K on a small screen, follow [Godot's guide](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html).
- Take advantage: maximum graphics quality costs no smoothness, only time.
- To record someone **playing**, use OBS: Movie Maker does not run in real time.
- On a Mac, `godot` is `/Applications/Godot.app/Contents/MacOS/Godot`.

Convert each shot to MP4 to edit it:

```bash
ffmpeg -i trailer_out/shot_1.ogv -c:v libx264 -crf 16 -pix_fmt yuv420p -c:a aac trailer_out/shot_1.mp4
```

## 2. Edit with HyperFrames (only with OK)

In its own folder, **outside** the Godot project:

```bash
npx hyperframes init trailer
```

```bash
npx hyperframes preview
```

```bash
npx hyperframes render
```

The last two, inside that folder. It brings its own skills for the agent:

- Claude Code: `claude plugin marketplace add heygen-com/hyperframes` and `claude plugin install hyperframes@hyperframes`.
- Cursor: `npx skills add heygen-com/hyperframes`, and pick **Core Skills**.

With that, ask `/hyperframes` for the edit with the approved shot list. The titles use the font and colors from `VISUAL.md`. Show the preview before the final render.

`hyperframes cloud render` uploads the video to a service: ask first. The local render does not need it.

## Anti-patterns

- Starting with the studio's logo.
- Showing something the game does not do.
- Recording with the FPS counter or the colliders on screen.
- Music downloaded from anywhere: the platform takes the video down.
- Putting the HyperFrames project, with its `node_modules`, inside the game.

The recording and the MP4 conversion were tested with Godot 4.8. The HyperFrames part comes from its documentation.
