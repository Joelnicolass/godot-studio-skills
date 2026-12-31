#!/usr/bin/env bash
# Instala skills, commands, subagentes (Cursor y/o Claude Code) y/o addons Godot.
#   ./install.sh                      # ~/.cursor/skills, commands, agents
#   ./install.sh --claude             # ~/.claude/skills, commands, agents
#   ./install.sh --all                # los dos
#   ./install.sh --project            # ./.cursor/ (o ./.claude/ con --claude) del cwd
#   ./install.sh --addon GODOT_ROOT   # addons/mp_kit → GODOT_ROOT/addons/mp_kit
# AgentKit se instala desde github.com/Joelnicolass/godot-studio-playtest (este script lo trae, con su módulo
# determinism). example/addons/agent_kit/ de acá es una copia de referencia del mismo módulo, no la fuente de instalación.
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
Instalador del kit Godot studio (skills + commands + subagentes + addons).

  ./install.sh                      ~/.cursor/skills, commands y agents (Cursor, default)
  ./install.sh --claude             ~/.claude/skills, commands y agents (Claude Code)
  ./install.sh --all                Cursor y Claude Code
  ./install.sh --project            ./.cursor/ del cwd (./.claude/ con --claude; los dos con --all)
  ./install.sh --dest DIR           Skills en DIR (commands y agents al lado)
  ./install.sh --addon GODOT_ROOT [mp_kit|agent_kit|fsm_kit|plat_kit|rts_kit|prop_kit|grass_kit|perception_kit|spill_kit|bot_kit|grid_kit|turn_kit|wallet_kit|command_kit|unlock_kit|stat_kit|deck_kit|dice_kit|gesture_kit|warmup_kit|jiggle_kit|post_kit|sky_kit|mist_kit|roto_kit|hair_kit|filter_kit|graph_kit|ground_kit|impostor_kit|stroke_kit|fire_kit|tree_kit|all]
                                    Copia el addon al proyecto Godot (default: mp_kit)
                                    agent_kit se instala desde godot-studio-playtest
  ./install.sh --addon-only GODOT_ROOT [mp_kit|agent_kit|fsm_kit|plat_kit|rts_kit|prop_kit|grass_kit|perception_kit|spill_kit|bot_kit|grid_kit|turn_kit|wallet_kit|command_kit|unlock_kit|stat_kit|deck_kit|dice_kit|gesture_kit|warmup_kit|jiggle_kit|post_kit|sky_kit|mist_kit|roto_kit|hair_kit|filter_kit|graph_kit|ground_kit|impostor_kit|stroke_kit|fire_kit|tree_kit|all]
                                    Solo el addon
  ./install.sh --agent-addon GODOT_ROOT
                                    Alias de --addon GODOT_ROOT agent_kit
  ./install.sh --no-playtest        No instales skills/command/agente de playtest
  ./install.sh --list               Qué se instalaría
  ./install.sh --pack               Genera dist/godot-studio-skills.zip

  npx skills add Joelnicolass/godot-studio-skills -g -a cursor -y
  npx skills add Joelnicolass/godot-studio-playtest -g -a cursor -y
  npx skills add Joelnicolass/godot-studio-skills -g -a claude-code -y
  npx skills add Joelnicolass/godot-studio-playtest -g -a claude-code -y

AgentKit / playtester: https://github.com/Joelnicolass/godot-studio-playtest
Checkout local (prioridad): ../godot-studio-playtest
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
      DEST="${2:?--dest requiere un directorio}"
      shift 2
      ;;
    --addon)
      GODOT_ROOT="${2:?--addon requiere la raíz del proyecto Godot}"
      shift 2
      if [[ $# -gt 0 && "$1" != -* ]]; then
        ADDON_WHICH="$1"
        shift
      fi
      ;;
    --addon-only)
      GODOT_ROOT="${2:?--addon-only requiere la raíz del proyecto Godot}"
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
      GODOT_ROOT="${2:?--agent-addon requiere la raíz del proyecto Godot}"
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
      echo "Opción desconocida: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "$DO_SKILLS" -eq 1 && ! -d "$SRC" ]]; then
  echo "No encuentro ${SRC}. ¿Corrés el script desde el zip/repo descomprimido?" >&2
  exit 1
fi

if [[ "$DO_COMMANDS" -eq 1 && ! -d "$CMD_SRC" ]]; then
  echo "No encuentro ${CMD_SRC}." >&2
  exit 1
fi

if [[ "$DO_AGENTS" -eq 1 && ! -d "$AGENT_SRC" ]]; then
  echo "No encuentro ${AGENT_SRC}." >&2
  exit 1
fi

needs_local_addons() {
  case "$ADDON_WHICH" in
    agent_kit) return 1 ;;
    *) return 0 ;;
  esac
}

if [[ -n "$GODOT_ROOT" ]] && needs_local_addons && [[ ! -d "$ADDONS_ROOT" ]]; then
  echo "No encuentro ${ADDONS_ROOT}" >&2
  exit 1
fi

if [[ "$DO_SKILLS" -eq 1 ]]; then
  for name in "${SKILL_NAMES[@]}"; do
    if [[ ! -f "${SRC}/${name}/SKILL.md" ]]; then
      echo "Falta skill: ${SRC}/${name}/SKILL.md" >&2
      exit 1
    fi
  done
fi

# Cursor y Claude Code comparten layout: <base>/{skills,commands,agents}.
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
    echo "GODOT_STUDIO_PLAYTEST=${explicit} no tiene install.sh" >&2
    return 1
  fi
  local sibling
  sibling="$(cd "${ROOT}/.." && pwd)/godot-studio-playtest"
  if [[ -x "${sibling}/install.sh" ]]; then
    echo "playtest  ${sibling} (checkout local)" >&2
    echo "$sibling"
    return 0
  fi
  if ! command -v git >/dev/null 2>&1; then
    echo "Hace falta git para clonar ${PLAYTEST_REPO}" >&2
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
    echo "El clone de playtest no tiene install.sh" >&2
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
    echo "Aviso: no instalé AgentKit/playtester. Cloná https://github.com/Joelnicolass/godot-studio-playtest y corré su ./install.sh" >&2
    return 0
  fi
  echo
  echo "Módulo playtest ($(harness_label "$harness")) → ${PLAYTEST_ROOT}"
  case "${MODE}:${harness}" in
    global:cursor) "${PLAYTEST_ROOT}/install.sh" --global ;;
    project:cursor) "${PLAYTEST_ROOT}/install.sh" --project ;;
    # El instalador de playtest solo conoce ~/.cursor: a Claude Code va por --dest.
    *) "${PLAYTEST_ROOT}/install.sh" --dest "$(resolve_skill_dest "$harness")" ;;
  esac
}

install_playtest_addon() {
  local project="$1"
  local root
  if ! root="$(ensure_playtest)"; then
    echo "No pude obtener godot-studio-playtest para instalar AgentKit." >&2
    echo "  git clone ${PLAYTEST_REPO}" >&2
    echo "  ./install.sh --addon ${project}" >&2
    exit 1
  fi
  echo "Módulo playtest (addon) → ${root}"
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
    echo "No encuentro ${src}" >&2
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
    echo "No existe el proyecto Godot: ${project}" >&2
    exit 1
  fi
  if [[ ! -f "${project}/project.godot" ]]; then
    echo "No hay project.godot en ${project} — pasá la raíz del proyecto Godot." >&2
    exit 1
  fi
  case "$which" in
    mp_kit)
      copy_one_addon "$project" "mp_kit"
      mkdir -p "${project}/.vscode"
      cp "${ADDONS_ROOT}/mp_kit/editor/mpkit.code-snippets" "${project}/.vscode/mpkit.code-snippets"
      echo "snippets  ${project}/.vscode/mpkit.code-snippets"
      echo
      echo "Habilitá el plugin MpKit (autoload). CI/headless, en project.godot:"
      echo '  MpKit="*res://addons/mp_kit/mp_kit.gd"'
      echo "Ejemplos: addons/mp_kit/examples/minimal_2d (lo que escribe Setup game) y arena_2d. Primeros pasos: addons/mp_kit/QUICKSTART.md."
      ;;
    agent_kit)
      install_playtest_addon "$project"
      ;;
    fsm_kit)
      copy_one_addon "$project" "fsm_kit"
      echo
      echo "Habilitá el plugin FsmKit (tipos FsmMachine / FsmState, sin autoload)."
      echo "Ejemplo: addons/fsm_kit/examples/minimal_2d (Idle, Move, Hurt)."
      ;;
    plat_kit)
      copy_one_addon "$project" "plat_kit"
      echo
      echo "Habilitá el plugin PlatKit (tipo PlatMotor, sin autoload)."
      echo "InputMap: move_left, move_right, jump."
      echo "Ejemplo: addons/plat_kit/examples/minimal_2d (sin código)."
      ;;
    rts_kit)
      copy_one_addon "$project" "rts_kit"
      echo
      echo "Habilitá el plugin RtsKit (sin autoload). Teclas por defecto: Proyecto > Herramientas > RtsKit: Add default input actions."
      echo "Arrancá desde addons/rts_kit/examples/minimal_2d (lo mínimo), skirmish_3d o skirmish_2d."
      ;;
    prop_kit)
      copy_one_addon "$project" "prop_kit"
      echo
      echo "Habilitá el plugin PropKit (sin autoload). Los props cortan el navmesh en el grupo prop_obstruction,"
      echo "en una capa de colisión que el navmesh no parsea. Arrancá desde addons/prop_kit/examples/minimal_3d, forest_3d o grove_2d."
      ;;
    grass_kit)
      copy_one_addon "$project" "grass_kit"
      echo
      echo "Habilitá el plugin GrassKit (sin autoload). Agregá un GrassField3D (se arma solo), seleccionalo y pintá"
      echo "con los pinceles arriba de la vista 3D. Arrancá desde addons/grass_kit/examples/minimal_3d o grass_3d."
      ;;
    perception_kit)
      copy_one_addon "$project" "perception_kit"
      echo
      echo "Habilitá el plugin PerceptionKit (sin autoload; las manijas del editor). Un PerceptionSensor3D en la cabeza,"
      echo "un PerceptionTarget3D en lo que ve. Arrancá desde addons/perception_kit/examples/minimal_3d, minimal_2d o guards_3d."
      ;;
    spill_kit)
      copy_one_addon "$project" "spill_kit"
      echo
      echo "Habilitá el plugin SpillKit (sin autoload; el costo en el inspector). Un SpillSource3D en el pecho con su SpillType,"
      echo "un SpillPool3D en el nivel; hit() y die() desde el juego. Arrancá desde addons/spill_kit/examples/minimal_3d o substances_3d."
      ;;
    bot_kit)
      copy_one_addon "$project" "bot_kit"
      echo
      echo "Habilitá el plugin BotKit (sin autoload; la vista y las manijas del editor). Un Bot3D hijo del personaje,"
      echo "que lee bot.input donde leía Input; enemigos en el grupo bot_target; el navmesh horneado. Arrancá desde addons/bot_kit/examples/minimal_3d o arena_3d."
      echo "Un bot por turnos que elige por puntaje: un BotBrain con un BotOption por acción (addons/bot_kit/examples/turn_based)."
      ;;
    grid_kit)
      copy_one_addon "$project" "grid_kit"
      echo
      echo "Habilitá el plugin GridKit (sin autoload). Las reglas usan HexGrid o SquareGrid (datos puros, la misma API) y el mapa se guarda en un GridLayout;"
      echo "en la escena, un GridBoard con un GridView3D hijo, GridCursor para marcar y el pincel de la barra GridKit en la vista 3D. Arrancá desde addons/grid_kit/examples/minimal_3d (hexágonos) o squares_3d."
      ;;
    turn_kit)
      copy_one_addon "$project" "turn_kit"
      echo
      echo "Habilitá el plugin TurnKit (sin autoload). Las reglas usan TurnCycle (datos puros; fases, tiempo por turno y jugador inicial que rota son opcionales);"
      echo "en la escena, un TurnClock con un TurnSeat hijo por jugador. Arrancá desde addons/turn_kit/examples/minimal."
      ;;
    wallet_kit)
      copy_one_addon "$project" "wallet_kit"
      echo
      echo "Habilitá el plugin WalletKit (sin autoload). Las reglas usan Purse (datos puros: montos, topes, sustitutos con tasa con WalletSubstitute, payment_for);"
      echo "en la escena, un Wallet con los valores en el inspector. Arrancá desde addons/wallet_kit/examples/minimal."
      ;;
    command_kit)
      copy_one_addon "$project" "command_kit"
      echo
      echo "Habilitá el plugin CommandKit (sin autoload). Cada jugada es una función de tu juego, do_<nombre>(seat, args…), con can_<nombre> y undo_<nombre> opcionales;"
      echo "un nodo GameCommands (o un CommandLog en tus reglas) las corre, las anota y las repite. Arrancá desde addons/command_kit/examples/minimal."
      ;;
    unlock_kit)
      copy_one_addon "$project" "unlock_kit"
      echo
      echo "Habilitá el plugin UnlockKit (sin autoload). Las reglas usan UnlockGraph (datos puros: can_unlock, why_not, buy(id, pay), unlock, lock; un grafo por jugador con tree.new_graph());"
      echo "en la escena, un UnlockTree con UnlockEntry hijos (una adentro de otra la requiere) y un UnlockTreeView opcional. Arrancá desde addons/unlock_kit/examples/minimal."
      ;;
    stat_kit)
      copy_one_addon "$project" "stat_kit"
      echo
      echo "Habilitá el plugin StatKit (sin autoload). Las reglas usan StatSheet (datos puros: base + StatModifier en orden ADD → PERCENT → MUL → SET, límites, remove_source);"
      echo "en la escena, un StatBlock con base_values y start_modifiers en el inspector, que muestra los valores finales. Arrancá desde addons/stat_kit/examples/minimal."
      ;;
    deck_kit)
      copy_one_addon "$project" "deck_kit"
      echo
      echo "Habilitá el plugin DeckKit (sin autoload). Las reglas usan CardStack (datos puros: draw_to, move, move_at, shuffle(rng), refill_from) con cartas CardData;"
      echo "en la escena, un Deck (con rng_seed), CardPile para la mano y el descarte y un HandView opcional. Arrancá desde addons/deck_kit/examples/minimal."
      ;;
    dice_kit)
      copy_one_addon "$project" "dice_kit"
      echo
      echo "Habilitá el plugin DiceKit (sin autoload). Las reglas usan DieData.roll(n, rng) o DiceRoll.of(dice, rng): sum(), count(tag); d4 a d20 listos en addons/dice_kit/dice;"
      echo "en la escena, un DiceRoller (con rng_seed y el botón Roll del inspector) y una DiceTray3D opcional. Arrancá desde addons/dice_kit/examples/minimal."
      ;;
    gesture_kit)
      copy_one_addon "$project" "gesture_kit"
      echo
      echo "Habilitá el plugin GestureKit (sin autoload). Un GestureArea (Full Rect, con el HUD encima) avisa tapped, double_tapped, long_pressed, swiped, dragged, pinched y twisted,"
      echo "y puede apretar acciones desde el inspector. Con el mouse: un clic es un dedo, Alt + arrastrar son dos. Arrancá desde addons/gesture_kit/examples/minimal."
      ;;
    warmup_kit)
      copy_one_addon "$project" "warmup_kit"
      echo
      echo "Habilitá el plugin WarmupKit (sin autoload). Poné un Warmup en el nivel (scan encuentra lo que nombran tus exports) con warmup_screen.tscn en screen,"
      echo "y arrancá la partida con finished. Desde un menú: WarmupScreen.change_scene(get_tree(), ruta). Arrancá desde addons/warmup_kit/examples/minimal."
      ;;
    jiggle_kit)
      copy_one_addon "$project" "jiggle_kit"
      echo
      echo "Habilitá el plugin JiggleKit (sin autoload). Poné un Jiggle3D sobre las mallas blandas (un sombrero, orejas, una gelatina) con un preset en profile,"
      echo "dale a sus materiales jiggle_standard.gdshader (o #include jiggle.gdshaderinc en el tuyo) y apretá Wobble. Arrancá desde addons/jiggle_kit/examples/minimal."
      ;;
    post_kit)
      copy_one_addon "$project" "post_kit"
      echo
      echo "Habilitá el plugin PostKit (sin autoload). Poné un PostStack en el nivel con su cámara, su sol y un preset (presets/high.tres, medium o low),"
      echo "alimentá speed_amount con la velocidad y llamá a fire(punto) en las explosiones; apretá Fire a kick para verlo en la vista 3D. Arrancá desde addons/post_kit/examples/minimal."
      ;;
    sky_kit)
      copy_one_addon "$project" "sky_kit"
      echo
      echo "Habilitá el plugin SkyKit (sin autoload). Agregá un SkyComposer con una receta de addons/sky_kit/recipes/, hecha única (Make Unique (Recursive) en el"
      echo "inspector: el archivo del kit es compartido), para dibujar el cielo del WorldEnvironment, y un SkyDayCycle (su propia copia de la paleta earth); mové su hour"
      echo "en el inspector para ver el amanecer, el mediodía y la noche. Arrancá desde addons/sky_kit/examples/minimal."
      ;;
    mist_kit)
      copy_one_addon "$project" "mist_kit"
      echo
      echo "Habilitá el plugin MistKit (sin autoload). Agregá un MistField3D sobre el suelo (follow = la cámara o el jugador sobre un mundo grande) y un MistStirrer3D"
      echo "a los pies de cada cuerpo que camina a través de la bruma; reproducí con play() efectos de addons/mist_kit/presets/ y pintá con el pincel Mask dónde puede estar. Arrancá desde addons/mist_kit/examples/minimal."
      ;;
    roto_kit)
      copy_one_addon "$project" "roto_kit"
      echo
      echo "Habilitá el plugin RotoKit para la tira de poses y Preview in steps (sin autoload). Poné un Rotoscope al lado del AnimationPlayer o del AnimationTree de un personaje, elegí un ritmo de"
      echo "addons/roto_kit/presets/ (en dos, en tres, dibujado a mano, stop motion) y probá Preview in steps. Arrancá desde addons/roto_kit/examples/minimal."
      ;;
    hair_kit)
      copy_one_addon "$project" "hair_kit"
      echo
      echo "Habilitá el plugin HairKit (sin autoload). Poné cards de pelo sobre tu personaje con addons/hair_kit/blender/hair_cards.py (Blender 4.2 o más nuevo), dale a la malla Hair un material"
      echo "de addons/hair_kit/presets/materials/ y agregá un HairLocks3D bajo su Skeleton3D; pelaje: un HairShells3D bajo cualquier malla con UVs. Arrancá desde addons/hair_kit/examples/minimal."
      ;;
    filter_kit)
      copy_one_addon "$project" "filter_kit"
      echo
      echo "Habilitá el plugin FilterKit (sin autoload; agrega Load palette). Poné un ScreenFilter en el nivel con un estilo de addons/filter_kit/styles/: layer -1 en 3D,"
      echo "1 en 2D con el HUD en 2 o más. Un juego de pixel art conserva sus propios píxeles con set_override(&\"pixel_size\", 0.0). Arrancá desde addons/filter_kit/examples/minimal."
      ;;
    graph_kit)
      copy_one_addon "$project" "graph_kit"
      echo
      echo "GraphKit no tiene nada que habilitar. Datos: LinkGraph.organic(20, 10.0, rng). En el mundo: un LinkGraph3D o LinkGraph2D con tu escena para cada punto"
      echo "y cada conexión. En pantalla: un LinkGraphMap. Arrancá desde addons/graph_kit/examples/minimal."
      ;;
    ground_kit)
      copy_one_addon "$project" "ground_kit"
      echo
      echo "GroundKit no tiene nada que habilitar. Es para Forward+ (Mobile también; en Compatibility no se dibuja). Poné un SoftGround3D con una capa de"
      echo "addons/ground_kit/layers/ y un GroundSteps3D en el personaje, a la altura de los pies. Arrancá desde addons/ground_kit/examples/surfaces."
      ;;
    impostor_kit)
      copy_one_addon "$project" "impostor_kit"
      echo
      echo "ImpostorKit no tiene nada que habilitar. Es solo para Forward+. Creá un recurso ImpostorSet, poné tus escenas en models y apretá Take the photos;"
      echo "un modelo se cambia con Impostor3D y miles con make_field(). Arrancá desde addons/impostor_kit/examples/minimal."
      ;;
    tree_kit)
      copy_one_addon "$project" "tree_kit"
      echo
      echo "Habilitá el plugin TreeKit (sin autoload). Hace falta Blender 4.2 o más nuevo para hacer los árboles, no para jugar. Creá un TreeRecipe,"
      echo "o guardá en tu juego una copia de examples/minimal/trees/grove.tres, cambiá su folder, y apretá Grow. Arrancá desde addons/tree_kit/examples/minimal."
      ;;
    stroke_kit)
      copy_one_addon "$project" "stroke_kit"
      echo
      echo "Habilitá el plugin StrokeKit (sin autoload; es para los botones de formas). Agregá un Stroke3D o un Stroke2D, arrastrá a style uno de"
      echo "addons/stroke_kit/styles/ y llamá play() o play_between(desde, hasta). Arrancá desde addons/stroke_kit/examples/minimal."
      ;;
    fire_kit)
      copy_one_addon "$project" "fire_kit"
      echo
      echo "FireKit no tiene nada que habilitar. Agregá un Flames3D o un Flames2D (ya es una fogata), elegí qué arde en shape y arrastrá a style uno de"
      echo "addons/fire_kit/styles/. Arrancá desde addons/fire_kit/examples/minimal."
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
      echo "Addon desconocido: ${which} (mp_kit | agent_kit | fsm_kit | plat_kit | rts_kit | prop_kit | grass_kit | perception_kit | spill_kit | bot_kit | grid_kit | turn_kit | wallet_kit | command_kit | unlock_kit | stat_kit | deck_kit | dice_kit | gesture_kit | warmup_kit | jiggle_kit | post_kit | sky_kit | mist_kit | roto_kit | hair_kit | filter_kit | graph_kit | ground_kit | impostor_kit | stroke_kit | fire_kit | tree_kit | all)" >&2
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
  echo "Commands (producto / PRD / RFC):"
  for f in "${CMD_SRC}"/*.md; do
    echo "  - /$(basename "$f" .md)"
  done
  echo
  echo "Subagentes:"
  for name in "${AGENT_FILES[@]}"; do
    echo "  - ${name%.md}"
  done
  echo
  echo "Addons (este repo):"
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
  echo "AgentKit / playtester (repo aparte, este instalador lo trae):"
  echo "  https://github.com/Joelnicolass/godot-studio-playtest"
  echo "  ./install.sh --addon /path/to/godot-project agent_kit"
  echo
  echo "Destino Cursor (default):      ${HOME}/.cursor/{skills,commands,agents}"
  echo "Destino Claude Code (--claude): ${HOME}/.claude/{skills,commands,agents}"
  echo "Con --project: $(pwd)/.cursor/ o $(pwd)/.claude/"
  exit 0
fi

# Deja anotado dónde está este repo, para que un agente encuentre el instalador desde la carpeta de un juego.
# En un proyecto (--project) no: ese archivo podría subirse al repo del juego con una ruta de esta máquina.
write_source_note() {
  local target="$1"
  [[ "$MODE" == "project" ]] && return 0
  cat >"${target}/godot-kits/installed-from.md" <<EOF
# Desde dónde se instalaron estas skills

- Carpeta del repo: \`${ROOT}\`
- Instalar un kit en un juego: \`bash "${ROOT}/install.sh" --addon-only /ABS/GODOT_ROOT <kit>\`
- Versión de cada kit: \`grep -H '^version=' "${ROOT}"/addons/*/plugin.cfg\`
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
    echo "Listo (skills). Sesión nueva en ${label} para recargar."
    echo "  qué kit usar: godot-kits"
    echo "  arquitectura: godot-layered-architecture"
    echo "  composición:  godot-composition-first"
    echo "  calidad:      godot-code-quality"
    echo "  multiplayer:  godot-mp-kit"
    echo "  orquestador:  godot-studio-workflow"
    echo "  memoria:      godot-studio-memory"
    echo "  visual qa:    godot-visual-qa"
    echo "  tests:        godot-testing"
    echo "  determinismo: godot-determinism"
    echo "  animación:    godot-animation"
    echo "  juicy:        godot-juicy"
    echo "  fsm:          godot-fsm"
    echo "  plataformas:  godot-platformer-2d"
    echo "  rts:          godot-rts-kit"
    echo "  props:        godot-prop-kit"
    echo "  grass:        godot-grass-kit"
    echo "  perception:   godot-perception-kit"
    echo "  spill:        godot-spill-kit"
    echo "  bots:         godot-bot-kit"
    echo "  tableros:     godot-grid-kit"
    echo "  turnos:       godot-turn-kit"
    echo "  recursos:     godot-wallet-kit"
    echo "  jugadas:      godot-command-kit"
    echo "  desbloqueos:  godot-unlock-kit"
    echo "  estadísticas: godot-stat-kit"
    echo "  cartas:       godot-deck-kit"
    echo "  dados:        godot-dice-kit"
    echo "  gestos:       godot-gesture-kit"
    echo "  precalentar:  godot-warmup-kit"
    echo "  temblor:      godot-jiggle-kit"
    echo "  postproceso:  godot-post-kit"
    echo "  cielo:        godot-sky-kit"
    echo "  bruma:        godot-mist-kit"
    echo "  rotoscopia:   godot-roto-kit"
    echo "  pelo:         godot-hair-kit"
    echo "  look:         godot-filter-kit"
    echo "  grafos:       godot-graph-kit"
    echo "  suelo:        godot-ground-kit"
    echo "  modelos lejanos: godot-impostor-kit"
    echo "  tajos:        godot-stroke-kit"
    echo "  fuego:        godot-fire-kit"
    echo "  materiales:   godot-material-maker"
    echo "  modelos 3D:   godot-infinigen, godot-blender-skills, godot-blender-mcp, godot-unirig, godot-meshoptimizer"
    echo "  hacer árboles: godot-vegetation (TreeKit)"
    echo "  herramientas: godot-rapier (física), godot-lygia (shaders), godot-hyperframes (tráiler)"
    echo "  investigar:   godot-feature-research"
    echo "  mecánicas:    godot-game-design"
    echo "  dirección:    godot-vfx-direction (efectos con peso), godot-impact-direction (golpes)"
  fi

  if [[ "$DO_COMMANDS" -eq 1 ]]; then
    CMD_DEST="$(resolve_command_dest "$harness")"
    echo
    install_commands "$CMD_DEST"
    echo
    echo "Listo (commands). En ${label}: /implement-feature, /add-juicy, /add-state-machine, /add-platformer-2d, /add-rts-controls, /add-props, /add-grass, /add-perception, /add-spill, /add-bots, /add-grid, /add-turns, /add-wallet, /add-commands, /add-unlocks, /add-stats, /add-deck, /add-dice, /add-gestures, /add-warmup, /add-jiggle, /add-post, /add-sky, /add-mist, /add-rotoscope, /add-hair, /add-filter, /add-graph, /add-ground, /add-impostors, /add-stroke, /add-fire, /add-trees, /create-material, /research-feature, /create-prd, …"
  fi

  if [[ "$DO_AGENTS" -eq 1 ]]; then
    echo
    install_agents "$(resolve_agent_dest "$harness")"
    echo
    echo "Listo (subagentes). Sesión nueva para recargar. El principal orquesta; no implementa el juego entero solo."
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
  echo "Nada que hacer." >&2
  exit 1
fi
