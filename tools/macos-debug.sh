#!/usr/bin/env bash
# Captures a debug log from a trackpad running the macos_debug firmware on a
# Mac. Sets up its own Python environment on first run (needs only the
# python3 that ships with the Xcode Command Line Tools).
#
#   tools/macos-debug.sh [logfile]   default: logs/session-<date>-<time>.log
#
# The log starts with a header (macOS version, the trackpad's USB entry),
# then the timestamped console output. Stop with Ctrl-C.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV="${PLOOPY_DEBUG_VENV:-$HOME/.cache/ploopy-debug-venv}"
LOG="${1:-$HERE/logs/session-$(date +%Y%m%d-%H%M%S).log}"

if [ ! -x "$VENV/bin/python" ]; then
    echo "==> Creating Python environment in $VENV"
    python3 -m venv "$VENV"
    "$VENV/bin/python" -m pip install --quiet --upgrade pip
    "$VENV/bin/python" -m pip install --quiet hidapi
fi

mkdir -p "$(dirname "$LOG")"
{
    echo "# capture started $(date '+%Y-%m-%d %H:%M:%S %z')"
    if command -v sw_vers >/dev/null; then
        echo "# $(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion)) $(uname -m)"
        # 0xFEED is the Pavonis vendor id (65261 in decimal, as ioreg prints it).
        ioreg -p IOUSB -l -w0 | grep -B2 -A30 '"idVendor" = 65261' | grep -E '"(USB Product Name|idProduct|bcdDevice|USB Address|Device Speed|locationID)"' | sed 's/^[ |+-]*/#   /' || echo "#   trackpad not found on USB"
    fi
} >"$LOG"

echo "==> Logging to $LOG"
# console.py truncates its logfile, so append through tee to keep the header.
"$VENV/bin/python" -u "$HERE/tools/console.py" | tee -a "$LOG"
