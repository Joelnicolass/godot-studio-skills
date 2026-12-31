#!/usr/bin/env bash
# Install skills, commands, subagents (Cursor and/or Claude Code), and/or Godot addons.
#   ./install.sh                      # ~/.cursor/skills, commands, agents
#   ./install.sh --claude             # ~/.claude/skills, commands, agents
#   ./install.sh --all                # both
#   ./install.sh --project            # ./.cursor/ (or ./.claude/ with --claude) of cwd
#   ./install.sh --addon GODOT_ROOT   # addons/mp_kit → GODOT_ROOT/addons/mp_kit
# AgentKit is installed from github.com/Joelnicolass/godot-studio-playtest (this script fetches it, including its
# determinism module). example/addons/agent_kit/ here is a reference copy of the same module, not the install source.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${ROOT}/skills"
CMD_SRC="${ROOT}/commands"
AGENT_SRC="${ROOT}/agents"
ADDONS_ROOT="${ROOT}/addons"
PLAYTEST_REPO="${GODOT_STUDIO_PLAYTEST_REPO:-https://github.com/Joelnicolass/godot-studio-playtest.git}"
PLAYTEST_REF="${GODOT_STUDIO_PLAYTEST_REF:-main}"
SKILL_NAMES=(
  godot-kits
  godot-layered-architecture
  godot-composition-first
  godot-code-quality
  godot-mp-kit
  godot-studio-workflow
  godot-testing
  godot-determinism
  godot-animation
  godot-juicy
  godot-fsm
  godot-platformer-2d
  godot-rts-kit
  godot-prop-kit
  godot-grass-kit
  godot-perception-kit
  godot-spill-kit
  godot-bot-kit
  godot-grid-kit
  godot-turn-kit
  godot-wallet-kit
  godot-command-kit
  godot-unlock-kit
  godot-stat-kit
  godot-deck-kit
  godot-dice-kit
  godot-gesture-kit
  godot-warmup-kit
  godot-jiggle-kit
  godot-post-kit
  godot-sky-kit
  godot-mist-kit
  godot-roto-kit
  godot-hair-kit
  godot-filter-kit
  godot-graph-kit
  godot-ground-kit
  godot-impostor-kit
  godot-stroke-kit
  godot-fire-kit
  godot-material-maker
  godot-infinigen
  godot-vegetation
  godot-blender-skills
  godot-blender-mcp
  godot-unirig
  godot-meshoptimizer
  godot-rapier
  godot-lygia
  godot-hyperframes
  godot-feature-research
  godot-game-design
  godot-vfx-direction
  godot-impact-direction
  godot-visual-qa
  godot-studio-memory
)
AGENT_FILES=(
  studio-tech-lead.md
  studio-developer.md
  studio-reviewer.md
  studio-tester.md
  studio-visual.md
)

MODE="global"
HARNESS="cursor"
PLAYTEST_ROOT=""
DEST=""
CMD_DEST=""
GODOT_ROOT=""
ADDON_WHICH="mp_kit"
DO_SKILLS=1
DO_COMMANDS=1
DO_AGENTS=1
DO_PLAYTEST=1

usage() {
  cat <<'EOF'
Godot studio kit installer (skills + commands + subagents + addons).

  ./install.sh                      ~/.cursor/skills, commands, and agents (Cursor, default)
  ./install.sh --claude             ~/.claude/skills, commands, and agents (Claude Code)
  ./install.sh --all                Cursor and Claude Code
  ./install.sh --project            ./.cursor/ of cwd (./.claude/ with --claude; both with --all)
  ./install.sh --dest DIR           Skills in DIR (commands and agents alongside)
  ./install.sh --addon GODOT_ROOT [mp_kit|agent_kit|fsm_kit|plat_kit|rts_kit|prop_kit|grass_kit|perception_kit|spill_kit|bot_kit|grid_kit|turn_kit|wallet_kit|command_kit|unlock_kit|stat_kit|deck_kit|dice_kit|gesture_kit|warmup_kit|jiggle_kit|post_kit|sky_kit|mist_kit|roto_kit|hair_kit|filter_kit|graph_kit|ground_kit|impostor_kit|stroke_kit|fire_kit|tree_kit|all]
                                    Copy the addon into the Godot project (default: mp_kit)
                                    agent_kit is installed from godot-studio-playtest
  ./install.sh --addon-only GODOT_ROOT [mp_kit|agent_kit|fsm_kit|plat_kit|rts_kit|prop_kit|grass_kit|perception_kit|spill_kit|bot_kit|grid_kit|turn_kit|wallet_kit|command_kit|unlock_kit|stat_kit|deck_kit|dice_kit|gesture_kit|warmup_kit|jiggle_kit|post_kit|sky_kit|mist_kit|roto_kit|hair_kit|filter_kit|graph_kit|ground_kit|impostor_kit|stroke_kit|fire_kit|tree_kit|all]
                                    Addon only
  ./install.sh --agent-addon GODOT_ROOT
                                    Alias of --addon GODOT_ROOT agent_kit
  ./install.sh --no-playtest        Skip playtest skills/command/agent
  ./install.sh --list               What would be installed
  ./install.sh --pack               Build dist/godot-studio-skills.zip

  npx skills add Joelnicolass/godot-studio-skills -g -a cursor -y
  npx skills add Joelnicolass/godot-studio-playtest -g -a cursor -y
  npx skills add Joelnicolass/godot-studio-skills -g -a claude-code -y
  npx skills add Joelnicolass/godot-studio-playtest -g -a claude-code -y

AgentKit / playtester: https://github.com/Joelnicolass/godot-studio-playtest
Local checkout (preferred): ../godot-studio-playtest
Override: GODOT_STUDIO_PLAYTEST=/path  GODOT_STUDIO_PLAYTEST_REF=main

EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --project)
      MODE="project"
      shift
      ;;
    --global|-g)
      MODE="global"
      shift
      ;;
    --cursor)
      HARNESS="cursor"
      shift
      ;;
    --claude)
      HARNESS="claude"
      shift
      ;;
    --all)
      HARNESS="all"
      shift
      ;;
    --dest)
      MODE="custom"
      DEST="${2:?--dest requires a directory}"
      shift 2
      ;;
    --addon)
      GODOT_ROOT="${2:?--addon requires the Godot project root}"
      shift 2
      if [[ $# -gt 0 && "$1" != -* ]]; then
        ADDON_WHICH="$1"
        shift
      fi
      ;;
    --addon-only)
      GODOT_ROOT="${2:?--addon-only requires the Godot project root}"
      DO_SKILLS=0
      DO_COMMANDS=0
      DO_AGENTS=0
      shift 2
      if [[ $# -gt 0 && "$1" != -* ]]; then
        ADDON_WHICH="$1"
        shift
      fi
      ;;
    --agent-addon)
      GODOT_ROOT="${2:?--agent-addon requires the Godot project root}"
      ADDON_WHICH="agent_kit"
      shift 2
      ;;
    --no-playtest)
      DO_PLAYTEST=0
      shift
      ;;
    --list)
      MODE="list"
      shift
      ;;
    --pack)
      exec "${ROOT}/pack.sh"
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "$DO_SKILLS" -eq 1 && ! -d "$SRC" ]]; then
  echo "Cannot find ${SRC}. Run the script from the unpacked zip/repo?" >&2
  exit 1
fi

if [[ "$DO_COMMANDS" -eq 1 && ! -d "$CMD_SRC" ]]; then
  echo "Cannot find ${CMD_SRC}." >&2
  exit 1
fi

if [[ "$DO_AGENTS" -eq 1 && ! -d "$AGENT_SRC" ]]; then
  echo "Cannot find ${AGENT_SRC}." >&2
  exit 1
fi

needs_local_addons() {
  case "$ADDON_WHICH" in
    agent_kit) return 1 ;;
    *) return 0 ;;
  esac
}

if [[ -n "$GODOT_ROOT" ]] && needs_local_addons && [[ ! -d "$ADDONS_ROOT" ]]; then
  echo "Cannot find ${ADDONS_ROOT}" >&2
  exit 1
fi

if [[ "$DO_SKILLS" -eq 1 ]]; then
  for name in "${SKILL_NAMES[@]}"; do
    if [[ ! -f "${SRC}/${name}/SKILL.md" ]]; then
      echo "Missing skill: ${SRC}/${name}/SKILL.md" >&2
      exit 1
    fi
  done
fi

# Cursor and Claude Code share one layout: <base>/{skills,commands,agents}.
harness_list() {
  if [[ "$MODE" == "custom" ]]; then
    echo "custom"
    return
  fi
  case "$HARNESS" in
    all) echo "cursor claude" ;;
    *) echo "$HARNESS" ;;
  esac
}

harness_label() {
  case "$1" in
    cursor) echo "Cursor" ;;
    claude) echo "Claude Code" ;;
    *) echo "$DEST" ;;
  esac
}

harness_base() {
  case "$MODE" in
    global) echo "${HOME}/.$1" ;;
    project) echo "$(pwd)/.$1" ;;
    custom) (cd "$(dirname "$DEST")" && pwd) ;;
    *) echo "" ;;
  esac
}

resolve_skill_dest() {
  if [[ "$MODE" == "custom" ]]; then
    echo "$DEST"
  else
    echo "$(harness_base "$1")/skills"
  fi
}

resolve_command_dest() {
  echo "$(harness_base "$1")/commands"
}

resolve_agent_dest() {
  echo "$(harness_base "$1")/agents"
}

ensure_playtest() {
  local explicit="${GODOT_STUDIO_PLAYTEST:-}"
  if [[ -n "$explicit" ]]; then
    if [[ -x "${explicit}/install.sh" ]]; then
      echo "$explicit"
      return 0
    fi
    echo "GODOT_STUDIO_PLAYTEST=${explicit} has no install.sh" >&2
    return 1
  fi
  local sibling
  sibling="$(cd "${ROOT}/.." && pwd)/godot-studio-playtest"
  if [[ -x "${sibling}/install.sh" ]]; then
    echo "playtest  ${sibling} (local checkout)" >&2
    echo "$sibling"
    return 0
  fi
  if ! command -v git >/dev/null 2>&1; then
    echo "git is required to clone ${PLAYTEST_REPO}" >&2
    return 1
  fi
  local cache="${XDG_CACHE_HOME:-${HOME}/.cache}/godot-studio-playtest"
  if [[ -d "${cache}/.git" ]]; then
    echo "playtest  fetch ${PLAYTEST_REF} → ${cache}" >&2
    git -C "$cache" fetch --depth 1 origin "$PLAYTEST_REF" >&2
    git -C "$cache" checkout -q --detach FETCH_HEAD
  else
    mkdir -p "$(dirname "$cache")"
    rm -rf "$cache"
    echo "playtest  clone ${PLAYTEST_REPO} (${PLAYTEST_REF})" >&2
    git clone --depth 1 --branch "$PLAYTEST_REF" "$PLAYTEST_REPO" "$cache" >&2
  fi
  if [[ ! -x "${cache}/install.sh" ]]; then
    echo "Playtest clone has no install.sh" >&2
    return 1
  fi
  echo "$cache"
}

install_playtest_harness() {
  local harness="$1"
  [[ "$DO_PLAYTEST" -eq 1 ]] || return 0
  [[ "$DO_SKILLS" -eq 1 || "$DO_COMMANDS" -eq 1 || "$DO_AGENTS" -eq 1 ]] || return 0
  if [[ -z "$PLAYTEST_ROOT" ]] && ! PLAYTEST_ROOT="$(ensure_playtest)"; then
    PLAYTEST_ROOT=""
    echo "Warning: AgentKit/playtester was not installed. Clone https://github.com/Joelnicolass/godot-studio-playtest and run its ./install.sh" >&2
    return 0
  fi
  echo
  echo "Playtest module ($(harness_label "$harness")) → ${PLAYTEST_ROOT}"
  case "${MODE}:${harness}" in
    global:cursor) "${PLAYTEST_ROOT}/install.sh" --global ;;
    project:cursor) "${PLAYTEST_ROOT}/install.sh" --project ;;
    # The playtest installer only knows ~/.cursor: Claude Code goes through --dest.
    *) "${PLAYTEST_ROOT}/install.sh" --dest "$(resolve_skill_dest "$harness")" ;;
  esac
}

install_playtest_addon() {
  local project="$1"
  local root
  if ! root="$(ensure_playtest)"; then
    echo "Could not obtain godot-studio-playtest to install AgentKit." >&2
    echo "  git clone ${PLAYTEST_REPO}" >&2
    echo "  ./install.sh --addon ${project}" >&2
    exit 1
  fi
  echo "Playtest module (addon) → ${root}"
  "${root}/install.sh" --addon-only "$project"
}

addon_version() {
  [[ -f "$1/plugin.cfg" ]] || return 0
  sed -n 's/^version="\(.*\)"$/\1/p' "$1/plugin.cfg"
}

copy_one_addon() {
  local project="$1"
  local name="$2"
  local src="${ADDONS_ROOT}/${name}"
  if [[ ! -d "$src" ]]; then
    echo "Cannot find ${src}" >&2
    exit 1
  fi
  local dest="${project}/addons/${name}"
  local old_version="" new_version
  old_version="$(addon_version "$dest")"
  new_version="$(addon_version "$src")"
  mkdir -p "${project}/addons"
  rm -rf "$dest"
  cp -R "$src" "$dest"
  # A dev checkout may have installed the relay's dependency: the game gets the sources, not node_modules.
  find "$dest" -name node_modules -type d -prune -exec rm -rf {} +
  if [[ -f "${dest}/cli.sh" ]]; then
    chmod +x "${dest}/cli.sh"
  fi
  if [[ -n "$old_version" ]]; then
    echo "addon  ${dest}  (${old_version} → ${new_version})"
  else
    echo "addon  ${dest}  (${new_version})"
  fi
}

install_addon() {
  local project="$1"
  local which="$2"
  if [[ ! -d "$project" ]]; then
    echo "Godot project does not exist: ${project}" >&2
    exit 1
  fi
  if [[ ! -f "${project}/project.godot" ]]; then
    echo "No project.godot in ${project} — pass the Godot project root." >&2
    exit 1
  fi
  case "$which" in
    mp_kit)
      copy_one_addon "$project" "mp_kit"
      mkdir -p "${project}/.vscode"
      cp "${ADDONS_ROOT}/mp_kit/editor/mpkit.code-snippets" "${project}/.vscode/mpkit.code-snippets"
      echo "snippets  ${project}/.vscode/mpkit.code-snippets"
      echo
      echo "Enable the MpKit plugin (autoload). CI/headless, in project.godot:"
      echo '  MpKit="*res://addons/mp_kit/mp_kit.gd"'
      echo "Examples: addons/mp_kit/examples/minimal_2d (what Setup game writes) and arena_2d. First steps: addons/mp_kit/QUICKSTART.md."
      ;;
    agent_kit)
      install_playtest_addon "$project"
      ;;
    fsm_kit)
      copy_one_addon "$project" "fsm_kit"
      echo
      echo "Enable the FsmKit plugin (FsmMachine / FsmState types, no autoload)."
      echo "Example: addons/fsm_kit/examples/minimal_2d (Idle, Move, Hurt)."
      ;;
    plat_kit)
      copy_one_addon "$project" "plat_kit"
      echo
      echo "Enable the PlatKit plugin (PlatMotor type, no autoload)."
      echo "InputMap: move_left, move_right, jump."
      echo "Example: addons/plat_kit/examples/minimal_2d (no code)."
      ;;
    rts_kit)
      copy_one_addon "$project" "rts_kit"
      echo
      echo "Enable the RtsKit plugin (no autoload). Default keys: Project > Tools > RtsKit: Add default input actions."
      echo "Start from addons/rts_kit/examples/minimal_2d (the minimum), skirmish_3d or skirmish_2d."
      ;;
    prop_kit)
      copy_one_addon "$project" "prop_kit"
      echo
      echo "Enable the PropKit plugin (no autoload). Props cut the navmesh in group prop_obstruction,"
      echo "on a collision layer the navmesh does not parse. Start from addons/prop_kit/examples/minimal_3d, forest_3d or grove_2d."
      ;;
    grass_kit)
      copy_one_addon "$project" "grass_kit"
      echo
      echo "Enable the GrassKit plugin (no autoload). Add a GrassField3D (it sets itself up), select it and paint"
      echo "with the brushes on top of the 3D view. Start from addons/grass_kit/examples/minimal_3d or grass_3d."
      ;;
    perception_kit)
      copy_one_addon "$project" "perception_kit"
      echo
      echo "Enable the PerceptionKit plugin (no autoload; the handles in the editor). A PerceptionSensor3D on the head,"
      echo "a PerceptionTarget3D on what it sees. Start from addons/perception_kit/examples/minimal_3d, minimal_2d or guards_3d."
      ;;
    spill_kit)
      copy_one_addon "$project" "spill_kit"
      echo
      echo "Enable the SpillKit plugin (no autoload; the cost in the inspector). A SpillSource3D at the chest with its SpillType,"
      echo "a SpillPool3D in the level; hit() and die() from the game. Start from addons/spill_kit/examples/minimal_3d or substances_3d."
      ;;
    bot_kit)
      copy_one_addon "$project" "bot_kit"
      echo
      echo "Enable the BotKit plugin (no autoload; its sight and handles in the editor). A Bot3D as a child of the character,"
      echo "which reads bot.input where it read Input; enemies in the group bot_target; the navmesh baked. Start from addons/bot_kit/examples/minimal_3d or arena_3d."
      echo "A turn-based bot that picks by score: a BotBrain with one BotOption per action (addons/bot_kit/examples/turn_based)."
      ;;
    grid_kit)
      copy_one_addon "$project" "grid_kit"
      echo
      echo "Enable the GridKit plugin (no autoload). Your rules use HexGrid or SquareGrid (plain data, the same API) and the map is saved in a GridLayout;"
      echo "in the scene, a GridBoard with a GridView3D child, GridCursor to mark cells and the GridKit toolbar brush in the 3D view. Start from addons/grid_kit/examples/minimal_3d (hexagons) or squares_3d."
      ;;
    turn_kit)
      copy_one_addon "$project" "turn_kit"
      echo
      echo "Enable the TurnKit plugin (no autoload). Your rules use TurnCycle (plain data; phases, time per turn and a rotating first player are optional);"
      echo "in the scene, a TurnClock with one TurnSeat child per player. Start from addons/turn_kit/examples/minimal."
      ;;
    wallet_kit)
      copy_one_addon "$project" "wallet_kit"
      echo
      echo "Enable the WalletKit plugin (no autoload). Your rules use Purse (plain data: amounts, limits, substitutes with a rate via WalletSubstitute, payment_for);"
      echo "in the scene, a Wallet with its values in the inspector. Start from addons/wallet_kit/examples/minimal."
      ;;
    command_kit)
      copy_one_addon "$project" "command_kit"
      echo
      echo "Enable the CommandKit plugin (no autoload). Each move is a function of your game, do_<name>(seat, args…), with optional can_<name> and undo_<name>;"
      echo "a GameCommands node (or a CommandLog in your rules) runs them, records them and replays them. Start from addons/command_kit/examples/minimal."
      ;;
    unlock_kit)
      copy_one_addon "$project" "unlock_kit"
      echo
      echo "Enable the UnlockKit plugin (no autoload). The rules use UnlockGraph (plain data: can_unlock, why_not, buy(id, pay), unlock, lock; one graph per player with tree.new_graph());"
      echo "in the scene, an UnlockTree with UnlockEntry children (one inside another requires it) and an optional UnlockTreeView. Start from addons/unlock_kit/examples/minimal."
      ;;
    stat_kit)
      copy_one_addon "$project" "stat_kit"
      echo
      echo "Enable the StatKit plugin (no autoload). The rules use StatSheet (plain data: base + StatModifier in ADD → PERCENT → MUL → SET order, limits, remove_source);"
      echo "in the scene, a StatBlock with base_values and start_modifiers in the inspector, which shows the final values. Start from addons/stat_kit/examples/minimal."
      ;;
    deck_kit)
      copy_one_addon "$project" "deck_kit"
      echo
      echo "Enable the DeckKit plugin (no autoload). The rules use CardStack (plain data: draw_to, move, move_at, shuffle(rng), refill_from) with CardData cards;"
      echo "in the scene, a Deck (with an rng_seed), CardPile nodes for the hand and the discard and an optional HandView. Start from addons/deck_kit/examples/minimal."
      ;;
    dice_kit)
      copy_one_addon "$project" "dice_kit"
      echo
      echo "Enable the DiceKit plugin (no autoload). The rules use DieData.roll(n, rng) or DiceRoll.of(dice, rng): sum(), count(tag); d4 to d20 ready in addons/dice_kit/dice;"
      echo "in the scene, a DiceRoller (with an rng_seed and the inspector's Roll button) and an optional DiceTray3D. Start from addons/dice_kit/examples/minimal."
      ;;
    gesture_kit)
      copy_one_addon "$project" "gesture_kit"
      echo
      echo "Enable the GestureKit plugin (no autoload). A GestureArea (Full Rect, with the HUD on top) emits tapped, double_tapped, long_pressed, swiped, dragged, pinched and twisted,"
      echo "and can press actions from the inspector. With the mouse: a click is a finger, Alt + drag is two. Start from addons/gesture_kit/examples/minimal."
      ;;
    warmup_kit)
      copy_one_addon "$project" "warmup_kit"
      echo
      echo "Enable the WarmupKit plugin (no autoload). Put a Warmup in the level (scan finds what your exports point to) with warmup_screen.tscn in screen,"
      echo "and start the match on finished. From a menu: WarmupScreen.change_scene(get_tree(), path). Start from addons/warmup_kit/examples/minimal."
      ;;
    jiggle_kit)
      copy_one_addon "$project" "jiggle_kit"
      echo
      echo "Enable the JiggleKit plugin (no autoload). Put a Jiggle3D over the soft meshes (a hat, ears, a jelly) with a preset in profile,"
      echo "give their materials jiggle_standard.gdshader (or #include jiggle.gdshaderinc in yours) and press Wobble. Start from addons/jiggle_kit/examples/minimal."
      ;;
    post_kit)
      copy_one_addon "$project" "post_kit"
      echo
      echo "Enable the PostKit plugin (no autoload). Put a PostStack in the level with its camera, its sun and a preset (presets/high.tres, medium or low),"
      echo "feed speed_amount from the speed and call fire(point) on blasts; press Fire a kick to see it in the 3D view. Start from addons/post_kit/examples/minimal."
      ;;
    sky_kit)
      copy_one_addon "$project" "sky_kit"
      echo
      echo "Enable the SkyKit plugin (no autoload). Add a SkyComposer with a recipe from addons/sky_kit/recipes/, made unique (Make Unique (Recursive) in the"
      echo "inspector: the kit's file is shared), to draw the WorldEnvironment's sky, and a SkyDayCycle (its own copy of the earth palette); scrub its hour in the"
      echo "inspector to see sunrise, noon and night. Start from addons/sky_kit/examples/minimal."
      ;;
    mist_kit)
      copy_one_addon "$project" "mist_kit"
      echo
      echo "Enable the MistKit plugin (no autoload). Add a MistField3D over the ground (follow = the camera or the player over a big world) and a MistStirrer3D"
      echo "at the feet of each body that walks through; play() effects from addons/mist_kit/presets/ and paint where it lies with the Mask brush. Start from addons/mist_kit/examples/minimal."
      ;;
    roto_kit)
      copy_one_addon "$project" "roto_kit"
      echo
      echo "Enable the RotoKit plugin for the strip of poses and Preview in steps (no autoload). Put a Rotoscope next to a character's AnimationPlayer or AnimationTree, pick a beat from"
      echo "addons/roto_kit/presets/ (on twos, on threes, hand drawn, stop motion) and try Preview in steps. Start from addons/roto_kit/examples/minimal."
      ;;
    hair_kit)
      copy_one_addon "$project" "hair_kit"
      echo
      echo "Enable the HairKit plugin (no autoload). Lay hair cards on your character with addons/hair_kit/blender/hair_cards.py (Blender 4.2+), give the Hair mesh a material"
      echo "from addons/hair_kit/presets/materials/ and add a HairLocks3D under its Skeleton3D; fur: a HairShells3D under any mesh with UVs. Start from addons/hair_kit/examples/minimal."
      ;;
    filter_kit)
      copy_one_addon "$project" "filter_kit"
      echo
      echo "Enable the FilterKit plugin (no autoload; it adds Load palette). Put a ScreenFilter in the level with a style from addons/filter_kit/styles/: layer -1 in 3D,"
      echo "1 in 2D with the HUD on 2 or more. A pixel-art game keeps its own pixels with set_override(&\"pixel_size\", 0.0). Start from addons/filter_kit/examples/minimal."
      ;;
    graph_kit)
      copy_one_addon "$project" "graph_kit"
      echo
      echo "GraphKit has nothing to enable. Data: LinkGraph.organic(20, 10.0, rng). In the world: a LinkGraph3D or LinkGraph2D with your scene for each point"
      echo "and each link. On screen: a LinkGraphMap. Start from addons/graph_kit/examples/minimal."
      ;;
    ground_kit)
      copy_one_addon "$project" "ground_kit"
      echo
      echo "GroundKit has nothing to enable. It is for Forward+ (Mobile too; Compatibility does not draw it). Put a SoftGround3D with a layer from"
      echo "addons/ground_kit/layers/ and a GroundSteps3D on the character, at the height of its feet. Start from addons/ground_kit/examples/surfaces."
      ;;
    impostor_kit)
      copy_one_addon "$project" "impostor_kit"
      echo
      echo "ImpostorKit has nothing to enable. It is only for Forward+. Create an ImpostorSet resource, put your scenes in models and press Take the photos;"
      echo "one model is swapped with Impostor3D and thousands with make_field(). Start from addons/impostor_kit/examples/minimal."
      ;;
    tree_kit)
      copy_one_addon "$project" "tree_kit"
      echo
      echo "Enable the TreeKit plugin (no autoload). It takes Blender 4.2 or newer to make the trees, not to play. Create a TreeRecipe,"
      echo "or save in your game a copy of examples/minimal/trees/grove.tres, change its folder, and press Grow. Start from addons/tree_kit/examples/minimal."
      ;;
    stroke_kit)
      copy_one_addon "$project" "stroke_kit"
      echo
      echo "Enable the StrokeKit plugin (no autoload; it is for the shape buttons). Add a Stroke3D or a Stroke2D, drag one of"
      echo "addons/stroke_kit/styles/ to style and call play() or play_between(from, to). Start from addons/stroke_kit/examples/minimal."
      ;;
    fire_kit)
      copy_one_addon "$project" "fire_kit"
      echo
      echo "FireKit has nothing to enable. Add a Flames3D or a Flames2D (it is already a campfire), choose what burns in shape and drag one of"
      echo "addons/fire_kit/styles/ to style. Start from addons/fire_kit/examples/minimal."
      ;;
    all)
      install_addon "$project" "mp_kit"
      echo
      install_addon "$project" "agent_kit"
      echo
      install_addon "$project" "fsm_kit"
      echo
      install_addon "$project" "plat_kit"
      echo
      install_addon "$project" "rts_kit"
      echo
      install_addon "$project" "prop_kit"
      echo
      install_addon "$project" "grass_kit"
      echo
      install_addon "$project" "perception_kit"
      echo
      install_addon "$project" "spill_kit"
      echo
      install_addon "$project" "bot_kit"
      echo
      install_addon "$project" "grid_kit"
      echo
      install_addon "$project" "turn_kit"
      echo
      install_addon "$project" "wallet_kit"
      echo
      install_addon "$project" "command_kit"
      echo
      install_addon "$project" "unlock_kit"
      echo
      install_addon "$project" "stat_kit"
      echo
      install_addon "$project" "deck_kit"
      echo
      install_addon "$project" "dice_kit"
      echo
      install_addon "$project" "gesture_kit"
      echo
      install_addon "$project" "warmup_kit"
      echo
      install_addon "$project" "jiggle_kit"
      echo
      install_addon "$project" "post_kit"
      echo
      install_addon "$project" "sky_kit"
      echo
      install_addon "$project" "mist_kit"
      echo
      install_addon "$project" "roto_kit"
      echo
      install_addon "$project" "hair_kit"
      echo
      install_addon "$project" "filter_kit"
      install_addon "$project" "graph_kit"
      install_addon "$project" "ground_kit"
      install_addon "$project" "impostor_kit"
      install_addon "$project" "stroke_kit"
      echo
      install_addon "$project" "fire_kit"
      echo
      install_addon "$project" "tree_kit"
      ;;
    *)
      echo "Unknown addon: ${which} (mp_kit | agent_kit | fsm_kit | plat_kit | rts_kit | prop_kit | grass_kit | perception_kit | spill_kit | bot_kit | grid_kit | turn_kit | wallet_kit | command_kit | unlock_kit | stat_kit | deck_kit | dice_kit | gesture_kit | warmup_kit | jiggle_kit | post_kit | sky_kit | mist_kit | roto_kit | hair_kit | filter_kit | graph_kit | ground_kit | impostor_kit | stroke_kit | fire_kit | tree_kit | all)" >&2
      exit 1
      ;;
  esac
}

install_commands() {
  local target="$1"
  mkdir -p "$target"
  echo "Commands → ${target}"
  local f
  for f in "${CMD_SRC}"/*.md; do
    cp "$f" "${target}/$(basename "$f")"
    echo "  ok  $(basename "$f" .md)"
  done
}

install_agents() {
  local target="$1"
  mkdir -p "$target"
  echo "Agents → ${target}"
  local name
  for name in "${AGENT_FILES[@]}"; do
    cp "${AGENT_SRC}/${name}" "${target}/${name}"
    echo "  ok  ${name%.md}"
  done
}

if [[ "$MODE" == "list" ]]; then
  echo "Skills:"
  for name in "${SKILL_NAMES[@]}"; do
    echo "  - ${name}"
  done
  echo
  echo "Commands (product / PRD / RFC):"
  for f in "${CMD_SRC}"/*.md; do
    echo "  - /$(basename "$f" .md)"
  done
  echo
  echo "Subagents:"
  for name in "${AGENT_FILES[@]}"; do
    echo "  - ${name%.md}"
  done
  echo
  echo "Addons (this repo):"
  echo "  - addons/mp_kit     (./install.sh --addon /path/to/godot-project)"
  echo "  - addons/fsm_kit    (./install.sh --addon /path/to/godot-project fsm_kit)"
  echo "  - addons/plat_kit   (./install.sh --addon /path/to/godot-project plat_kit)"
  echo "  - addons/rts_kit    (./install.sh --addon /path/to/godot-project rts_kit)"
  echo "  - addons/prop_kit   (./install.sh --addon /path/to/godot-project prop_kit)"
  echo "  - addons/grass_kit  (./install.sh --addon /path/to/godot-project grass_kit)"
  echo "  - addons/perception_kit (./install.sh --addon /path/to/godot-project perception_kit)"
  echo "  - addons/spill_kit  (./install.sh --addon /path/to/godot-project spill_kit)"
  echo "  - addons/bot_kit    (./install.sh --addon /path/to/godot-project bot_kit)"
  echo "  - addons/grid_kit   (./install.sh --addon /path/to/godot-project grid_kit)"
  echo "  - addons/turn_kit   (./install.sh --addon /path/to/godot-project turn_kit)"
  echo "  - addons/wallet_kit (./install.sh --addon /path/to/godot-project wallet_kit)"
  echo "  - addons/command_kit (./install.sh --addon /path/to/godot-project command_kit)"
  echo "  - addons/unlock_kit (./install.sh --addon /path/to/godot-project unlock_kit)"
  echo "  - addons/stat_kit   (./install.sh --addon /path/to/godot-project stat_kit)"
  echo "  - addons/deck_kit   (./install.sh --addon /path/to/godot-project deck_kit)"
  echo "  - addons/dice_kit   (./install.sh --addon /path/to/godot-project dice_kit)"
  echo "  - addons/gesture_kit (./install.sh --addon /path/to/godot-project gesture_kit)"
  echo "  - addons/warmup_kit (./install.sh --addon /path/to/godot-project warmup_kit)"
  echo "  - addons/jiggle_kit (./install.sh --addon /path/to/godot-project jiggle_kit)"
  echo "  - addons/post_kit   (./install.sh --addon /path/to/godot-project post_kit)"
  echo "  - addons/sky_kit    (./install.sh --addon /path/to/godot-project sky_kit)"
  echo "  - addons/mist_kit   (./install.sh --addon /path/to/godot-project mist_kit)"
  echo "  - addons/roto_kit   (./install.sh --addon /path/to/godot-project roto_kit)"
  echo "  - addons/hair_kit   (./install.sh --addon /path/to/godot-project hair_kit)"
  echo "  - addons/filter_kit (./install.sh --addon /path/to/godot-project filter_kit)"
  echo "  - addons/graph_kit  (./install.sh --addon /path/to/godot-project graph_kit)"
  echo "  - addons/ground_kit (./install.sh --addon /path/to/godot-project ground_kit)"
  echo "  - addons/impostor_kit (./install.sh --addon /path/to/godot-project impostor_kit)"
  echo "  - addons/stroke_kit (./install.sh --addon /path/to/godot-project stroke_kit)"
  echo "  - addons/fire_kit (./install.sh --addon /path/to/godot-project fire_kit)"
  echo "  - addons/tree_kit (./install.sh --addon /path/to/godot-project tree_kit)"
  echo
  echo "AgentKit / playtester (separate repo, this installer fetches it):"
  echo "  https://github.com/Joelnicolass/godot-studio-playtest"
  echo "  ./install.sh --addon /path/to/godot-project agent_kit"
  echo
  echo "Cursor dest (default):       ${HOME}/.cursor/{skills,commands,agents}"
  echo "Claude Code dest (--claude): ${HOME}/.claude/{skills,commands,agents}"
  echo "With --project: $(pwd)/.cursor/ or $(pwd)/.claude/"
  exit 0
fi

# Leaves a note of where this repo is, so that an agent finds the installer from a game's folder.
# Not in a project (--project): that file could be pushed to the game's repo with a path of this machine.
write_source_note() {
  local target="$1"
  [[ "$MODE" == "project" ]] && return 0
  cat >"${target}/godot-kits/installed-from.md" <<EOF
# Where these skills were installed from

- Folder of the repo: \`${ROOT}\`
- Install a kit in a game: \`bash "${ROOT}/install.sh" --addon-only /ABS/GODOT_ROOT <kit>\`
- Version of each kit: \`grep -H '^version=' "${ROOT}"/addons/*/plugin.cfg\`
EOF
}

install_harness() {
  local harness="$1"
  local label
  label="$(harness_label "$harness")"
  if [[ "$DO_SKILLS" -eq 1 ]]; then
    TARGET="$(resolve_skill_dest "$harness")"
    mkdir -p "$TARGET"
    echo "Skills → ${TARGET}"
    for name in "${SKILL_NAMES[@]}"; do
      rm -rf "${TARGET}/${name}"
      cp -R "${SRC}/${name}" "${TARGET}/${name}"
      echo "  ok  ${name}"
    done
    write_source_note "$TARGET"
    echo
    echo "Done (skills). New ${label} session to reload."
    echo "  which kit:    godot-kits"
    echo "  architecture: godot-layered-architecture"
    echo "  composition:  godot-composition-first"
    echo "  quality:      godot-code-quality"
    echo "  multiplayer:  godot-mp-kit"
    echo "  orchestrator: godot-studio-workflow"
    echo "  memory:       godot-studio-memory"
    echo "  visual qa:    godot-visual-qa"
    echo "  tests:        godot-testing"
    echo "  determinism:  godot-determinism"
    echo "  animation:    godot-animation"
    echo "  juicy:        godot-juicy"
    echo "  fsm:          godot-fsm"
    echo "  platformer:   godot-platformer-2d"
    echo "  rts:          godot-rts-kit"
    echo "  props:        godot-prop-kit"
    echo "  grass:        godot-grass-kit"
    echo "  perception:   godot-perception-kit"
    echo "  spill:        godot-spill-kit"
    echo "  bots:         godot-bot-kit"
    echo "  boards:       godot-grid-kit"
    echo "  turns:        godot-turn-kit"
    echo "  resources:    godot-wallet-kit"
    echo "  moves:        godot-command-kit"
    echo "  unlocks:      godot-unlock-kit"
    echo "  stats:        godot-stat-kit"
    echo "  cards:        godot-deck-kit"
    echo "  dice:         godot-dice-kit"
    echo "  gestures:     godot-gesture-kit"
    echo "  warmup:       godot-warmup-kit"
    echo "  jiggle:       godot-jiggle-kit"
    echo "  post-process: godot-post-kit"
    echo "  sky:          godot-sky-kit"
    echo "  mist:         godot-mist-kit"
    echo "  rotoscope:    godot-roto-kit"
    echo "  hair:         godot-hair-kit"
    echo "  screen look:  godot-filter-kit"
    echo "  graphs:       godot-graph-kit"
    echo "  soft ground:  godot-ground-kit"
    echo "  far models:   godot-impostor-kit"
    echo "  slashes:      godot-stroke-kit"
    echo "  fire:         godot-fire-kit"
    echo "  materials:    godot-material-maker"
    echo "  3D models:    godot-infinigen, godot-blender-skills, godot-blender-mcp, godot-unirig, godot-meshoptimizer"
    echo "  making trees: godot-vegetation (TreeKit)"
    echo "  tools:        godot-rapier (physics), godot-lygia (shaders), godot-hyperframes (trailer)"
    echo "  research:     godot-feature-research"
    echo "  mechanics:    godot-game-design"
    echo "  direction:    godot-vfx-direction (effects with weight), godot-impact-direction (hits)"
  fi

  if [[ "$DO_COMMANDS" -eq 1 ]]; then
    CMD_DEST="$(resolve_command_dest "$harness")"
    echo
    install_commands "$CMD_DEST"
    echo
    echo "Done (commands). In ${label}: /implement-feature, /add-juicy, /add-state-machine, /add-platformer-2d, /add-rts-controls, /add-props, /add-grass, /add-perception, /add-spill, /add-bots, /add-grid, /add-turns, /add-wallet, /add-commands, /add-unlocks, /add-stats, /add-deck, /add-dice, /add-gestures, /add-warmup, /add-jiggle, /add-post, /add-sky, /add-mist, /add-rotoscope, /add-hair, /add-filter, /add-graph, /add-ground, /add-impostors, /add-stroke, /add-fire, /add-trees, /create-material, /research-feature, /create-prd, …"
  fi

  if [[ "$DO_AGENTS" -eq 1 ]]; then
    echo
    install_agents "$(resolve_agent_dest "$harness")"
    echo
    echo "Done (subagents). New session to reload. The main agent orchestrates; it does not implement the whole game alone."
  fi

  install_playtest_harness "$harness"
}

for harness in $(harness_list); do
  install_harness "$harness"
done

if [[ -n "$GODOT_ROOT" ]]; then
  echo
  install_addon "$GODOT_ROOT" "$ADDON_WHICH"
fi

if [[ "$DO_SKILLS" -eq 0 && "$DO_COMMANDS" -eq 0 && "$DO_AGENTS" -eq 0 && -z "$GODOT_ROOT" ]]; then
  echo "Nothing to do." >&2
  exit 1
fi
