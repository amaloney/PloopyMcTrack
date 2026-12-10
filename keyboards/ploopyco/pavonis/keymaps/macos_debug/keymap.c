// SPDX-License-Identifier: GPL-2.0-or-later
#include "../macos/keymap.c"

#include "usb_device_state.h"

// Host-facing state for diagnosing macOS problems, e.g. a pad left in
// Precision Touchpad mode after a KVM switch (macOS ignores those
// reports, so the pointer looks dead). Logged on every change, plus a
// heartbeat, because the console only receives output once a reader has
// attached: a line printed at boot is usually lost.

#ifndef PAVONIS_DEBUG_HEARTBEAT_MS
#    define PAVONIS_DEBUG_HEARTBEAT_MS 10000
#endif

static const char *usb_state_name(usb_configure_state_t usb_state) {
    switch (usb_state) {
        case USB_DEVICE_STATE_NO_INIT:
            return "no_init";
        case USB_DEVICE_STATE_INIT:
            return "init";
        case USB_DEVICE_STATE_CONFIGURED:
            return "configured";
        case USB_DEVICE_STATE_SUSPEND:
            return "suspend";
    }
    return "?";
}

static const char *host_os_name(os_variant_t host_os) {
    switch (host_os) {
        case OS_UNSURE:
            return "unsure";
        case OS_LINUX:
            return "linux";
        case OS_WINDOWS:
            return "windows";
        case OS_MACOS:
            return "macos";
        case OS_IOS:
            return "ios";
    }
    return "?";
}

typedef struct {
    usb_configure_state_t usb_state;
    os_variant_t          host_os;
    bool                  mouse_mode;
    bool                  gesture_trace;
} host_state_t;

extern bool digitizer_send_mouse_reports;

static host_state_t read_host_state(void) {
    return (host_state_t){
        .usb_state     = usb_device_state_get_configure_state(),
        .host_os       = detected_host_os(),
        .mouse_mode    = digitizer_send_mouse_reports || force_digitizer_send_mouse_reports,
        .gesture_trace = digitizer_gesture_trace,
    };
}

static void print_host_state(const char *tag, host_state_t state) {
    uprintf("DBG %s up=%lu usb=%s os=%s mode=%s trace=%d built=\"" __DATE__ " " __TIME__ "\"\n", tag, (unsigned long)timer_read32(), usb_state_name(state.usb_state), host_os_name(state.host_os), state.mouse_mode ? "mouse" : "ptp", (int)state.gesture_trace);
}

void pavonis_debug_report_task(void) {
    static bool         reported_once = false;
    static host_state_t last_state;
    static uint32_t     last_print_t = 0;

    const host_state_t state   = read_host_state();
    const bool         changed = !reported_once || state.usb_state != last_state.usb_state || state.host_os != last_state.host_os || state.mouse_mode != last_state.mouse_mode || state.gesture_trace != last_state.gesture_trace;
    if (changed) {
        if (!reported_once) {
            uprintf("DBG boot keymap=macos_debug built=" __DATE__ " " __TIME__ "\n");
        }
        print_host_state("state", state);
    } else if (timer_elapsed32(last_print_t) >= PAVONIS_DEBUG_HEARTBEAT_MS) {
        print_host_state("beat", state);
    } else {
        return;
    }
    reported_once = true;
    last_state    = state;
    last_print_t  = timer_read32();
}

// What actually reaches the host. The gesture trace only shows the engine's
// decisions, so a click or shortcut macOS received could not be told apart
// from one it invented. rules.mk wraps the two send functions with
// --wrap, which catches every source: gestures, force press, drag, mousekeys.
void __real_host_mouse_send(report_mouse_t *report);
void __real_host_keyboard_send(report_keyboard_t *report);

void __wrap_host_mouse_send(report_mouse_t *report) {
    static uint8_t last_buttons = 0;
    if (report->buttons != last_buttons) {
        uprintf("HID btn 0x%02X->0x%02X t=%lu\n", last_buttons, report->buttons, (unsigned long)timer_read32());
        last_buttons = report->buttons;
    }
    __real_host_mouse_send(report);
}

void __wrap_host_keyboard_send(report_keyboard_t *report) {
    uprintf("HID key mods=0x%02X keys=%02X %02X %02X %02X %02X %02X t=%lu\n", report->mods, report->keys[0], report->keys[1], report->keys[2], report->keys[3], report->keys[4], report->keys[5], (unsigned long)timer_read32());
    __real_host_keyboard_send(report);
}
