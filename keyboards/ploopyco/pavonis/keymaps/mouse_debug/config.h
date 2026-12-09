// SPDX-License-Identifier: GPL-2.0-or-later
// Diagnostic variant: the macos_debug firmware, but held in mouse mode on
// every host. Linux and Windows then run the same gesture engine as a Mac,
// so a gesture log can be captured on Linux, where the console is easy to
// read. Not for daily use: Linux loses its native touchpad gestures, and
// three-finger swipes send macOS shortcuts (Ctrl+arrow) to it.
#pragma once
#include "../macos_debug/config.h"
#define PAVONIS_FORCE_MOUSE_MODE
