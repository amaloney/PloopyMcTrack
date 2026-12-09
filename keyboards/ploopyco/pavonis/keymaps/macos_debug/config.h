// SPDX-License-Identifier: GPL-2.0-or-later
// Diagnostic variant of the macos keymap: identical tuning, gesture log
// ON at boot, plus "DBG" lines reporting USB state, detected host OS and
// mouse/Precision Touchpad mode. Flash this only while capturing a log
// (tools/macos-debug.sh or tools/console.py); console writes on every
// sensor report cost some pointer smoothness.
#pragma once
#include "../macos/config.h"
#undef DIGITIZER_MOUSE_GESTURE_TRACE_OFF
#define PAVONIS_DEBUG_REPORT
