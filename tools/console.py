#!/usr/bin/env python3
"""Reads the trackpad's QMK debug console and timestamps each line.

Use it with the macos_debug firmware to capture a gesture log for a bug
report. Needs the `hidapi` package (pip install hidapi); on a Mac,
tools/macos-debug.sh sets that up for you.

    python3 tools/console.py [logfile]

Each line is prefixed with milliseconds since start. Connects and
disconnects are logged too ("#" lines): the firmware soft-resets when a
host re-enumerates it (KVM switch), and the gap shows up there. Stop with
Ctrl-C.
"""
import sys
import time

import hid

VID = 0xFEED
CONSOLE_USAGE_PAGE = 0xFF31


def open_console():
    for interface in hid.enumerate(VID):
        if interface["usage_page"] == CONSOLE_USAGE_PAGE:
            device = hid.device()
            device.open_path(interface["path"])
            return device
    return None


def describe_interfaces():
    """One line per HID interface the host sees, to show which modes it was offered."""
    return [
        f"usage_page=0x{interface['usage_page']:04X} usage=0x{interface['usage']:02X} "
        f"interface={interface['interface_number']} product={interface['product_string']!r}"
        for interface in hid.enumerate(VID)
    ]


class Log:
    def __init__(self, path):
        self.out = open(path, "w") if path else None
        self.t0 = time.monotonic()

    def line(self, text):
        stamped = f"{(time.monotonic() - self.t0) * 1000:9.1f} {text}"
        print(stamped, flush=True)
        if self.out:
            self.out.write(stamped + "\n")
            self.out.flush()

    def event(self, text):
        self.line(f"# {time.strftime('%H:%M:%S')} {text}")


def main():
    log = Log(sys.argv[1] if len(sys.argv) > 1 else None)
    device = None
    buf = ""
    print("waiting for trackpad console...", file=sys.stderr)
    while True:
        if device is None:
            try:
                device = open_console()
            except OSError as error:
                # macOS: another app (e.g. QMK Toolbox) holds the console open.
                log.event(f"console found but could not be opened: {error}")
                time.sleep(2)
                continue
            if device is None:
                time.sleep(0.5)
                continue
            log.event("connected")
            for description in describe_interfaces():
                log.event(f"  hid {description}")
        try:
            data = device.read(64, 200)
        except OSError:
            log.event("disconnected")
            device.close()
            device = None
            buf = ""
            continue
        if not data:
            continue
        buf += bytes(data).split(b"\0", 1)[0].decode("ascii", "replace")
        while "\n" in buf:
            line, buf = buf.split("\n", 1)
            log.line(line)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
