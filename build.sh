#!/usr/bin/env bash
# Builds the macOS firmware for the Ploopy Pavonis Trackpad inside QMK's
# official build container. Needs only git and Docker.
#
#   ./build.sh [keymap]   -> build/ploopyco_pavonis_<keymap>.uf2  (default: macos)
set -o errexit -o nounset -o pipefail

# Firmware fork with the macOS mouse-fallback engine (qmk-trackpad-macos
# 1.2.1). Pinned to a commit so the source of every build is the same.
QMK_REPO="https://github.com/vukvukovich/qmk_firmware.git"
QMK_REF="768c0d1f49"
QMK_BRANCH="qmk-trackpad-macos"
IMAGE="ghcr.io/qmk/qmk_cli:latest"

KEYMAP="${1:-macos}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QMK_DIR="${QMK_DIR:-$HERE/.qmk_firmware}"
KEYMAPS_DIR="$HERE/keyboards/ploopyco/pavonis/keymaps"
FIRMWARE="ploopyco_pavonis_$KEYMAP.uf2"

die() {
    echo "error: $*" >&2
    exit 1
}

# Checked up front: both otherwise fail minutes later, deep in the build.
if [[ ! -d "$KEYMAPS_DIR/$KEYMAP" ]]; then
    available=""
    for keymap_dir in "$KEYMAPS_DIR"/*/; do
        available+="$(basename "$keymap_dir") "
    done
    die "no keymap '$KEYMAP'; choose one of: $available"
fi
docker info >/dev/null 2>&1 \
    || die "Docker isn't running (or this user can't reach it). Start Docker and try again."

if [[ ! -d "$QMK_DIR/.git" ]]; then
    echo "==> Cloning firmware ($QMK_BRANCH)"
    git clone --branch "$QMK_BRANCH" --single-branch "$QMK_REPO" "$QMK_DIR"
fi
# Offline is fine as long as the pinned commit is already there; checkout fails clearly if it isn't.
git -C "$QMK_DIR" fetch --quiet origin "$QMK_BRANCH" || echo "==> Fetch failed; using the local copy"
git -C "$QMK_DIR" checkout --quiet --force "$QMK_REF"
git -C "$QMK_DIR" submodule update --init --recursive --depth 1 --quiet

# Small engine fixes for the Pavonis, applied on top of the pinned commit.
# The forced checkout above restores the original files first, so this is
# safe to re-run. (No patch adds a new file, which checkout would not remove.)
for patch in "$HERE"/patches/*.patch; do
    echo "==> Applying $(basename "$patch")"
    git -C "$QMK_DIR" apply "$patch"
done

# Earlier versions of this script ran the container as root, which left a
# root-owned build folder that the container, now running as you, can't write.
if [[ -d "$QMK_DIR/.build" && ! -w "$QMK_DIR/.build" ]]; then
    die "$QMK_DIR/.build is owned by another user (an older root build). Remove it: sudo rm -rf '$QMK_DIR/.build'"
fi

# The previous build moves to build/YYYY/mm/dd/<name>_HH-MM-SS.uf2, stamped with
# when it was built (its modification time). Moving it out first also means a
# build that produces no file can't leave an old one looking new.
archive_previous_build() {
    local previous="$HERE/build/$FIRMWARE"
    [[ -f "$previous" ]] || return 0
    local day_dir archived
    day_dir="$HERE/build/$(date -r "$previous" +%Y/%m/%d)"
    archived="$day_dir/${FIRMWARE%.uf2}_$(date -r "$previous" +%H-%M-%S).uf2"
    mkdir -p "$day_dir"
    if [[ -e "$archived" ]]; then
        die "$archived already exists; not overwriting it"
    fi
    mv "$previous" "$archived"
    echo "==> Previous build kept as ${archived#"$HERE"/}"
}

mkdir -p "$HERE/build"
archive_previous_build
echo "==> Building ploopyco/pavonis:$KEYMAP"
# --user: files the build writes belong to you, not root (as in QMK's util/docker_cmd.sh).
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$QMK_DIR":/qmk_firmware:z \
    -v "$HERE":/qmk_userspace:z \
    -e QMK_USERSPACE=/qmk_userspace \
    -w /qmk_firmware \
    "$IMAGE" \
    make "ploopyco/pavonis:$KEYMAP" QMK_USERSPACE=/qmk_userspace

# QMK drops the .uf2 in the userspace root when building from a userspace,
# and in the firmware root otherwise.
for built in "$HERE/$FIRMWARE" "$QMK_DIR/$FIRMWARE"; do
    if [[ -f "$built" ]]; then
        mv -f "$built" "$HERE/build/"
    fi
done
[[ -f "$HERE/build/$FIRMWARE" ]] || die "the build finished but produced no $FIRMWARE"
ls -l "$HERE/build/$FIRMWARE"
