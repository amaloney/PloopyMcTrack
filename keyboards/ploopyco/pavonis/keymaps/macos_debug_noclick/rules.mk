OS_DETECTION_ENABLE = yes
CONSOLE_ENABLE = yes
# macos_debug's keymap.c wraps these to log what is sent to the host.
EXTRALDFLAGS += -Wl,--wrap=host_mouse_send -Wl,--wrap=host_keyboard_send
