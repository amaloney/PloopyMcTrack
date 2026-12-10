// Copyright 2026 Marvin
// SPDX-License-Identifier: GPL-2.0-or-later
//
// macOS keymap for the Ploopy Pavonis Trackpad. The pad has no keys, so
// the only real code here decides what a three-finger swipe sends.

#include QMK_KEYBOARD_H
#include "digitizer_mouse_fallback.h"

extern bool digitizer_gesture_trace; // digitizer_mouse_fallback.c: console gesture log on/off

const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {{{KC_NO}}};

#if defined(DIGITIZER_FORCE_CLICK) && defined(PAVONIS_HAPTIC_MOTOR)
// Haptic click for force presses, for Pavonis builds fitted with the
// optional vibration motor on HAPTICS_PIN. Pulses are timed from the housekeeping loop rather than
// with wait_ms(), so the pointer never pauses while the motor runs.
static uint32_t haptic_off_at = 0;
static bool     haptic_on     = false;

static void haptic_pulse(uint16_t ms) {
    gpio_write_pin_high(HAPTICS_PIN);
    haptic_on     = true;
    haptic_off_at = timer_read32() + ms;
}

void keyboard_post_init_user(void) {
    gpio_set_pin_output_push_pull(HAPTICS_PIN);
    gpio_write_pin_low(HAPTICS_PIN);
}

static void haptic_task(void) {
    if (haptic_on && (int32_t)(timer_read32() - haptic_off_at) >= 0) {
        gpio_write_pin_low(HAPTICS_PIN);
        haptic_on = false;
    }
}

void digitizer_force_click_changed(bool pressed, uint8_t buttons) {
    haptic_pulse(pressed ? HAPTIC_PRESS_MS : HAPTIC_RELEASE_MS);
}
#endif

#ifdef PAVONIS_DEBUG_REPORT
void pavonis_debug_report_task(void); // macos_debug/debug_report.c
#endif

#if (defined(DIGITIZER_FORCE_CLICK) && defined(PAVONIS_HAPTIC_MOTOR)) || defined(PAVONIS_DEBUG_REPORT)
void housekeeping_task_user(void) {
#    if defined(DIGITIZER_FORCE_CLICK) && defined(PAVONIS_HAPTIC_MOTOR)
    haptic_task();
#    endif
#    ifdef PAVONIS_DEBUG_REPORT
    pavonis_debug_report_task();
#    endif
}
#endif

extern uint8_t extract_mod_bits(uint16_t code); // quantum.c, not in a header

// tap_code16 presses the modifier and the arrow 1 ms apart, and macOS let
// that through to the app (word jump) instead of matching the Spaces
// hotkey. Press it the way a person would: modifier first, then the key.
static void tap_swipe_shortcut(uint16_t keycode) {
    const uint8_t mods = extract_mod_bits(keycode);
    register_mods(mods);
    wait_ms(DIGITIZER_SWIPE_MOD_LEAD_MS);
    tap_code(QK_MODS_GET_BASIC_KEYCODE(keycode));
    wait_ms(DIGITIZER_SWIPE_MOD_LEAD_MS);
    unregister_mods(mods);
}

// Swipes fire macOS keyboard shortcuts. On Windows and Linux the pad
// switches to the native Precision Touchpad protocol and the OS does its
// own gestures; if it ever falls back to mouse mode there, stay quiet,
// because these shortcuts mean other things on those systems.
static bool host_takes_mac_shortcuts(void) {
    switch (detected_host_os()) {
        case OS_WINDOWS:
        case OS_LINUX:
            if (digitizer_gesture_trace) uprintf("SWIPE dropped: host detected as linux/windows\n");
            return false;
        default:
            return true;
    }
}

// Two fingers sideways: back/forward, as browsers do on Linux and Windows.
void digitizer_page_swipe_action(digitizer_swipe_dir_t dir) {
    if (!host_takes_mac_shortcuts()) return;
    tap_swipe_shortcut(dir == DIGITIZER_SWIPE_DIR_RIGHT ? DIGITIZER_PAGE_SWIPE_RIGHT_KC : DIGITIZER_PAGE_SWIPE_LEFT_KC);
}

// Three fingers: switch desktop (Space), as GNOME does.
void digitizer_swipe_action(digitizer_swipe_dir_t dir) {
    if (!host_takes_mac_shortcuts()) return;
    switch (dir) {
        case DIGITIZER_SWIPE_DIR_RIGHT:
            tap_swipe_shortcut(DIGITIZER_SWIPE_RIGHT_KC);
            break;
        case DIGITIZER_SWIPE_DIR_LEFT:
            tap_swipe_shortcut(DIGITIZER_SWIPE_LEFT_KC);
            break;
        case DIGITIZER_SWIPE_DIR_DOWN:
            tap_swipe_shortcut(DIGITIZER_SWIPE_DOWN_KC);
            break;
        case DIGITIZER_SWIPE_DIR_UP:
            tap_swipe_shortcut(DIGITIZER_SWIPE_UP_KC);
            break;
    }
}
