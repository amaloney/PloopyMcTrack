// SPDX-License-Identifier: GPL-2.0-or-later
#include "../macos/keymap.c"

#ifdef PAVONIS_HAPTIC_MOTOR
#    error "mouse_debug defines keyboard_post_init_user, which the haptic motor code also needs"
#endif

void keyboard_post_init_user(void) {
    force_digitizer_send_mouse_reports = true;
}
