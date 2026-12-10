// SPDX-License-Identifier: GPL-2.0-or-later
// macos_debug with press-to-click off, to test the report that swipes
// stop working without it. Capture the same swipes on this and on
// macos_debug and compare the SWIPE lines.
#pragma once
#include "../macos_debug/config.h"
#undef DIGITIZER_FORCE_CLICK
