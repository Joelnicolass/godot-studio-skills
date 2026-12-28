---
name: godot-unirig
description: >-
  Gives a boneless 3D mesh a skeleton and weights with SkinTokens or UniRig
  (open source AI models) and makes it animatable in Godot 4. Use when a model
  has no rig, an animal, a monster or many characters need rigging, or the
  user names UniRig, SkinTokens or auto-rig. Needs an NVIDIA card; on a Mac,
  Rigify or the web demo. Ask before installing or uploading a model.
---

# Godot — automatic skeletons (SkinTokens, UniRig)

[UniRig](https://github.com/VAST-AI-Research/UniRig) looks at a mesh, builds a skeleton and spreads the weights. [SkinTokens](https://github.com/VAST-AI-Research/SkinTokens) is its successor, by the same authors: **start with that one**. Both are MIT.

## With what

| Situation | With what |
|---|---|
| NVIDIA card with 14 GB or more | SkinTokens |
| NVIDIA card with 8 GB | UniRig |
| Mac, or no NVIDIA card, and an ordinary humanoid | **Rigify**, which ships with Blender |
| Mac, and an animal or an odd creature | SkinTokens' [web demo](https://huggingface.co/spaces/VAST-AI/SkinTokens), or by hand in Blender |
| A hat, a tail or an ear that wobbles | No skeleton needed: [godot-jiggle-kit](../godot-jiggle-kit/SKILL.md) |

## Before (mandatory)

1. Ask what will be animated: it decides which bones matter (jaw, tail, fingers).
2. **The web demo uploads the model to a third party.** Get the OK, above all if it is not free to use.
3. Local: say that it downloads PyTorch, CUDA and the trained models, several GB, outside the game folder.
4. The mesh: a single closed piece, in a neutral pose (arms away from the body), in meters and with its transforms applied.

## Install SkinTokens (only with OK)

Python 3.11, CUDA 12.1 or newer and [uv](https://docs.astral.sh/uv/). Change `cu128` to the card's CUDA version:

```bash
git clone https://github.com/VAST-AI-Research/SkinTokens.git
cd SkinTokens
uv venv --python 3.11
source .venv/bin/activate
uv pip install torch==2.7.0 torchvision==0.22.0 torchaudio==2.7.0 --index-url https://download.pytorch.org/whl/cu128
uv pip install -r requirements.txt
uv pip install flash-attn --no-build-isolation
python download.py --model
```

## Flow

1. **Generate.** `--use_transfer` keeps the original's textures and scale:

   ```bash
   python demo.py --input dragon.glb --output dragon_rig.glb --use_transfer
   ```

2. **Review it in Blender** before animating anything. If a `glTF_not_exported` node shows up, delete it. In pose mode, bend elbows, knees, neck, tail and wings.
3. **Fix the skeleton, not the weights.** If a bone is missing or off, fix it in Blender, export, and ask for the weights only:

   ```bash
   python demo.py --input dragon_fixed.glb --output dragon_rig.glb --use_skeleton --use_transfer
   ```

4. **Name the bones** (`Head`, `Tail1`…). The generated ones do not say what they are, and the code and the animations look them up by name.
5. **Export** to an uncompressed `.glb`, into the entity's folder.

For a whole folder, `--input` and `--output` take folders.

## In Godot

- **A humanoid with another character's animations:** in the import, **Advanced…** › the `Skeleton3D` › Retarget › **Bone Map**, with `SkeletonProfileHumanoid`. The bones are assigned by hand, and the animations need the same profile in their import.
- **An animal or a monster:** the animations are made in Blender on this skeleton. No profile carries them over.
- How to animate and with what timing: [godot-animation](../godot-animation/SKILL.md).

## Anti-patterns

- Accepting the rig from the rest pose: bad weights only show when it bends.
- Animating first and fixing the skeleton later: the animations are lost.
- A main character with a face and fingers without checking every bone.
- Uploading a client's model to the web demo.

Not tested in this kit: the commands come from each repo's documentation. If one fails, look at its README before trying variations.
