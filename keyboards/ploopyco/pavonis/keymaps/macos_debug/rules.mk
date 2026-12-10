OS_DETECTION_ENABLE = yes
CONSOLE_ENABLE = yes
# keymap.c logs every report sent to the host by wrapping these two functions.
EXTRALDFLAGS += -Wl,--wrap=host_mouse_send -Wl,--wrap=host_keyboard_send
