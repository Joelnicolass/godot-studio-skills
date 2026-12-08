#!/bin/zsh
# HairKit lab: builds the examples' models from the chibi (models/ChiBi_Base.fbx) with the kit's
# Blender script, one hairstyle a file, into addons/hair_kit/examples/. From the repo root:
#   hairkit_lab/tools/make_examples.sh [path to Blender]
# The same seed gives the same files. Then import (godot --headless --path hairkit_lab --import).
set -e
BLENDER=${1:-/Applications/Blender.app/Contents/MacOS/Blender}
ROOT=${0:A:h:h:h}
LAB=$ROOT/hairkit_lab
OUT=$ROOT/addons/hair_kit/examples
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
cd $ROOT
$BLENDER -b --factory-startup -P $LAB/tools/chibi_prep.py -- $LAB/models/ChiBi_Base.fbx $TMP/chibi.blend > $TMP/prep.log 2>&1 \
	|| { cat $TMP/prep.log; exit 1; }
FACE=(--brows-curve BrowCurves --lashes-curve LashCurves)
build() {
	local out=$1
	shift
	$BLENDER -b $TMP/chibi.blend -P addons/hair_kit/blender/hair_cards.py -- --head Body --armature Rig \
		--seed 1 "$@" --out $OUT/$out > $TMP/build.log 2>&1 || { cat $TMP/build.log; exit 1; }
	echo "== $out"
	grep "^HAIR" $TMP/build.log
}
build minimal/chibi.glb --style lank,brows,lashes $FACE --length 0.4
build gallery/bob_bangs.glb --style bob,bangs,brows,lashes $FACE
build gallery/ponytail.glb --style ponytail,brows,lashes $FACE --length 0.32
build gallery/afro.glb --style afro,brows,lashes $FACE
build gallery/braid.glb --style braid,brows,lashes $FACE --curve BraidCurve
