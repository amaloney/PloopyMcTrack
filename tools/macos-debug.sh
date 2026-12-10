#!/usr/bin/env bash
# Captures a debug log from a trackpad running the macos_debug firmware on a
# Mac. Sets up its own Python environment on first run (needs only the
# python3 that ships with the Xcode Command Line Tools).
#
#   tools/macos-debug.sh [logfile]   default: logs/session-<date>-<time>.log
#
# The log starts with a header (macOS version, the trackpad's USB entry, the
# Mac's pointer and scroll settings), then the timestamped console output:
# the gesture trace plus "HID" lines for every button change and key report
# the trackpad sent. Stop with Ctrl-C.
set -o errexit -o nounset -o pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV="${PLOOPY_DEBUG_VENV:-$HOME/.cache/ploopy-debug-venv}"
LOG="${1:-$HERE/logs/session-$(date +%Y%m%d-%H%M%S).log}"

if [[ ! -x "$VENV/bin/python" ]]; then
    echo "==> Creating Python environment in $VENV"
    python3 -m venv "$VENV"
    "$VENV/bin/python" -m pip install --quiet --upgrade pip
    "$VENV/bin/python" -m pip install --quiet hidapi
fi

# The trackpad's own USB entry. ioreg lists each device as a "+-o" header
# followed by its properties; only the block whose idVendor is 0xFEED (65261,
# as ioreg prints it) is kept. grep -A used to run into the next device and
# report the hub instead. awk reads to the end so ioreg never gets SIGPIPE.
usb_entry() {
    ioreg -p IOUSB -l -w0 \
        | awk '
            /\+-o / { if (found) done = 1; else block = "" }
            !done { block = block $0 "\n" }
            /"idVendor" = 65261/ && !done { found = 1 }
            END { if (found) printf "%s", block }
        ' \
        | grep -E '"(USB Product Name|idProduct|bcdDevice|USB Address|Device Speed|locationID)"' \
        | sed 's/^[ |+-]*/#   /'
}

# Apps that rewrite mouse input before it reaches other apps; any of them can
# add clicks or change scrolling that the firmware never sent.
# ps, not pgrep: pgrep -l prints truncated names, and app paths contain spaces.
pointer_apps() {
    local pattern='karabiner|bettertouchtool|steermouse|logioptions|logimgr|linearmouse'
    pattern+='|/mos$|scroll ?reverser|smoothscroll'
    # shellcheck disable=SC2009
    ps -axo comm= \
        | grep -i -E "$pattern" \
        | sed 's|.*/||' \
        | sort -u \
        | paste -sd ' ' -
}

# Settings that change what the same reports do on screen: tracking speed
# scales the pointer, natural scrolling flips the wheel, scroll scaling sets
# wheel speed, and the double-click threshold decides whether two taps join.
#
# A setting never changed in System Settings has no stored value and macOS uses
# its default, so it prints as "default". Natural scrolling's default is spelled
# out, because it's on, and on top of the firmware's own natural scrolling that
# reverses the direction.
mac_settings() {
    local setting apps value
    for setting in com.apple.mouse.scaling com.apple.swipescrolldirection com.apple.scrollwheel.scaling \
        com.apple.mouse.doubleClickThreshold; do
        if ! value="$(defaults read -g "$setting" 2>/dev/null)"; then
            case "$setting" in
                com.apple.swipescrolldirection) value="default (natural scrolling on)" ;;
                *) value="default" ;;
            esac
        fi
        echo "#   $setting = $value"
    done
    apps="$(pointer_apps || true)"
    echo "#   input apps running: ${apps:-none}"
}

mkdir -p "$(dirname "$LOG")"
{
    echo "# capture started $(date '+%Y-%m-%d %H:%M:%S %z')"
    if command -v sw_vers >/dev/null; then
        echo "# $(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion)) $(uname -m)"
        usb_entry || echo "#   trackpad not found on USB"
        echo "# settings:"
        mac_settings
    fi
} >"$LOG"

echo "==> Logging to $LOG"
# console.py truncates its logfile, so append through tee to keep the header.
"$VENV/bin/python" -u "$HERE/tools/console.py" | tee -a "$LOG"
