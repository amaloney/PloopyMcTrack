# Ploopy Trackpad on macOS

This firmware makes the [Ploopy Pavonis Trackpad](https://ploopy.co) usable on a Mac. The pointer is steady and
precise, and scrolling is smooth, with momentum. A light touch moves the pointer and a firm press clicks and drags, like
a MacBook. Tap-to-click, two-finger right-click and three-finger swipes work too.

Firmware is the program that runs on the trackpad itself, not on your computer, so nothing is installed or run on the
Mac. Every setting is compiled into it: to change one, you edit a file, rebuild the firmware, and flash it again.

> **Status: in testing.** Built and flashed on one trackpad so far. Feedback welcome.

## Why the stock firmware feels so bad on a Mac

The Pavonis is a real multitouch trackpad. On Windows and Linux it uses Microsoft's **Precision Touchpad** protocol.
It reports where each finger is, and the operating system turns that into pointer movement, scrolling and gestures.

macOS doesn't support that protocol, and it offers no way for a non-Apple device to act as a trackpad. So on a Mac the
Pavonis pretends to be an ordinary mouse. The stock firmware's mouse mode passes on the sensor's raw movement without
smoothing it. That causes:

- a cursor that jitters while your finger is still, and jumps on fast moves;
- scrolling in chunky steps, like a mouse wheel's notches (macOS assumes a coarse wheel when a device doesn't say
  otherwise);
- no momentum and no useful gestures.

This firmware does the smoothing, scrolling and gesture work on the trackpad, so the Mac receives clean mouse input.

## What this firmware changes

The trackpad runs [QMK](https://qmk.fm), open-source firmware originally written for custom keyboards. Ploopy's
firmware for the Pavonis is QMK with trackpad support by George Norton. This repo builds on
[qmk-trackpad-macos](https://github.com/vukvukovich/qmk-trackpad-macos) by Vuk Vukovic, which rewrites the mouse mode
for macOS.

### Why not the official QMK repository?

QMK's official firmware lives at [qmk/qmk_firmware](https://github.com/qmk/qmk_firmware). The similarly named
[qmk/qmk.fm](https://github.com/qmk/qmk.fm) is the source of QMK's website, not the firmware. The official firmware
can't build anything for the Pavonis yet:

- it has no Pavonis board definition: `keyboards/ploopyco` there covers Ploopy's mice and trackballs only;
- it has no driver for the Pavonis's touch sensor, a Microchip maXTouch chip;
- its digitizer feature doesn't include the multitouch Precision Touchpad support or the fallback to mouse mode that
  this trackpad depends on.

All three live in George Norton's fork, which Ploopy uses for the Pavonis's own firmware. Vuk Vukovic's fork adds the
macOS mouse-mode engine to it. So `build.sh` downloads Vuk Vukovic's fork, fixed at one commit so every build gets the
same source. If this support is ever merged into official QMK, this repo could switch to it.

### What this repo adds

On top of that fork, this repo adds a keymap, its tuning, and ten patches.

In QMK, a keymap is the folder of settings and code for one particular setup. Despite the name, it holds much more than
key assignments. This repo's keymap is
[`keyboards/ploopyco/pavonis/keymaps/macos`](keyboards/ploopyco/pavonis/keymaps/macos), and its tuning lives in that
folder's `config.h` (see [Tuning](#tuning)).

The patches in [`patches/`](patches) are small fixes to the gesture code. `build.sh` applies them every time it builds:

- `0001-tap-hold-window`: taps may last up to 500 ms without making every click wait longer.
- `0002-force-click`: press-to-click and press-to-drag, described below.
- `0003-double-tap`: relaxed double and triple taps register. Before, the whole second tap had to finish within 150 ms.
- `0004-timer-wrap-fix`: a timer checked in the same millisecond it started could read as about 49 days. "Held longer
  than X" checks then passed at once.
- `0005-bootloader-hold`: the five-finger reboot needs a 1.5 s hold, so a resting hand can't trigger it by accident.
- `0006-scroll-acceleration`: faster finger movement scrolls further and coasts longer, like an Apple trackpad.
- `0007-touch-relative-press-and-swipe-trace`: press-to-click compares each touch with its own light-touch level. It
  used to use one level learned for the whole session, which could get stuck too low, so lifting a finger after
  pointing clicked. This patch also logs why a three-finger gesture didn't swipe.
- `0008-drag-lock`: during a tap-and-drag, lift and touch again within 600 ms to keep dragging, as on Linux.
- `0009-swipe-centroid`: three-finger swipes are measured at the center of all the fingers, from when the swipe begins.
  They used to follow whichever finger the sensor listed first. That finger changes mid-swipe, so swipes went the wrong
  way or not at all. A third finger landing 1 ms before the others no longer cancels the swipe.
- `0010-page-swipe`: a quick sideways two-finger swipe goes back or forward a page (Cmd+← / Cmd+→), as browsers do on
  Linux and Windows.
- `0011-coast-touch-is-not-a-tap`: touching the pad to stop a page that is still gliding only stops it. Resting two
  fingers for under about half a second used to right-click.
- `0012-page-swipe-flick`: speed now tells a page swipe from a sideways scroll. A quick flick goes back or forward, and
  anything slower scrolls right away. See [Back and forward](#back-and-forward).
- `0013-zoom-second-look`: a sideways flick where one finger starts late no longer zooms the page.

Every tuning value was set from logs recorded on a real Pavonis, not guessed. The comments in `config.h` give the
measurements.

|                               | Stock                               | This firmware                                                |
| ----------------------------- | ----------------------------------- | ------------------------------------------------------------ |
| Pointer at rest               | jitters                             | still (1-euro filter + rest anchor)                          |
| Pointer in motion             | twitchy                             | smooth; no real movement thrown away                         |
| Sensor glitches               | cursor teleports                    | rejected (median filter, teleport guard, checked I2C reads)  |
| Clicking                      | tap only                            | firm press clicks, light touch only points; tap-to-click too |
| Selecting / dragging          | tap-then-drag                       | press and drag, like a MacBook                               |
| Two-finger scroll             | chunky wheel notches                | continuous pixel scroll, macOS-native                        |
| Momentum scrolling            | none                                | yes, proportional to how hard you flick                      |
| Scroll acceleration           | none                                | slow = precise, fast = up to 4× further, like a MacBook      |
| Scroll direction              | macOS setting                       | natural, like a MacBook                                      |
| Two-finger tap right-click    | needs both fingers to land together | judged at lift, tolerant of staggered fingers                |
| Two-finger flick left/right   | —                                   | back / forward a page                                        |
| Three-finger swipe left/right | —                                   | switch Space                                                 |
| Three-finger swipe up/down    | —                                   | Mission Control / App Exposé                                 |
| Pinch                         | —                                   | zoom in/out (Cmd + / Cmd −)                                  |
| Windows / Linux               | Precision Touchpad                  | unchanged, still Precision Touchpad                          |

### What's not possible

macOS plays its gesture animations only for Apple's own trackpads, and ignores gesture events from any other device.
Those animations are Spaces sliding under your fingers, smooth pinch-zoom, the Notification Center swipe and Force
Touch. Swipes and pinch here press the matching keyboard shortcuts instead. You end up in the same place, but the
animation doesn't follow your fingers.

Press-to-click is a normal click, not Force Touch. macOS reads pressure only from Apple trackpads, so there's no "deep
press" (Look Up, pressure-sensitive drawing).

## Press-to-click

The Pavonis has no force sensor. It can measure how strongly each finger shows up: a fingertip pressed harder flattens
against the surface, and the signal rises. Once a finger has been down for 150 ms, the trackpad records that touch's
light-touch level. That adapts it to your fingers, dry or damp skin, and the USB port or hub it's plugged into. A press
that rises clearly above that level while the finger is nearly still is a click. It works like the click setting on a
Mac trackpad:

- One threshold decides light vs firm: `DIGITIZER_FORCE_CLICK_PCT` (default 28, meaning 28% above the touch's own light
  level). Lower it for a lighter click.
- Land, then press. A finger that comes down hard and stays hard sets its light level at that strength, so it doesn't
  click.
- Once pressed, it holds. Keep the finger down and move to drag or select, even if you press less hard. It lets go when
  you ease back to a light touch or lift.
- One finger only. Two fingers resting for a scroll read stronger than one, so two-finger touches never press-click.
  Tap with two fingers to right-click.

The Pavonis can be fitted with an optional vibration motor, which buzzes on press and release. To turn it on, remove the
`//` in front of `PAVONIS_HAPTIC_MOTOR` in `config.h`, then [rebuild](#build-it-yourself) and flash.

## Install

1. Download `ploopyco_pavonis_macos.uf2` from [Releases](../../releases), or [build it yourself](#build-it-yourself). A
   `.uf2` file is a firmware image in the format the trackpad's chip accepts.
2. Put the trackpad in bootloader mode. The bootloader is a small built-in program that accepts new firmware; in this
   mode the trackpad shows up on your Mac as a USB drive. The easy way is to rest five fingers on the pad and hold them
   there for about 1.5 seconds. It reboots (and buzzes, if the optional motor is fitted), and a drive called `RPI-RP2`
   appears in Finder. The stock firmware reboots the moment it sees five fingers, with no hold.

   If that doesn't work, unplug the trackpad and remove the bootloader cap on the back. Bridge the two gold holes with
   a paperclip and plug it back in ([Ploopy's guide](https://ploopyco.github.io/trackpad/appendices/programming/)).

3. Wait a few seconds for Finder to finish mounting the drive, then drag the `.uf2` onto `RPI-RP2`. The trackpad
   reboots by itself when it's done, and the drive disappears. If the drive is still there after about 5 seconds, the
   copy didn't work: drag the file onto it again.
4. Open **System Settings → Mouse**. The Pavonis shows up as a mouse, not a trackpad.
   - Tracking speed: to taste.
   - Scrolling speed: set it to the middle, which is what the scroll tuning assumes, then adjust to taste.
   - Natural scrolling: leave it off. The firmware already scrolls in the natural direction, so turning it on would
     reverse scrolling again.
5. Check the Space switching shortcuts in **System Settings → Keyboard → Keyboard Shortcuts → Mission Control**. _Move
   left/right a space_ (Ctrl ← / Ctrl →), _Mission Control_ (Ctrl ↑) and _Application windows_ (Ctrl ↓) must be turned
   on. They are on by default.

To go back to stock, use the same five-finger hold, then drag
[`stock/ploopyco_pavonis_default.uf2`](stock/ploopyco_pavonis_default.uf2) (Ploopy's original firmware) onto `RPI-RP2`.

## Gestures

| Gesture                       | Does                                                            |
| ----------------------------- | --------------------------------------------------------------- |
| Firm press                    | left click                                                      |
| Firm press, then move         | drag / select text                                              |
| One-finger tap                | left click                                                      |
| Two-finger tap                | right click                                                     |
| Three-finger tap              | middle click                                                    |
| Tap, then touch and hold      | drag; lift and touch within 0.6 s to keep dragging, tap to drop |
| Two-finger drag               | scroll; flick for momentum                                      |
| Two-finger flick right/left   | back / forward a page (Cmd+← / Cmd+→)                           |
| Two-finger pinch              | zoom (Cmd + / Cmd −)                                            |
| Three-finger swipe left/right | next/previous Space                                             |
| Three-finger swipe up         | Mission Control                                                 |
| Three-finger swipe down       | App Exposé                                                      |
| Five fingers, held 1.5 s      | reboot into bootloader (for flashing)                           |

### Back and forward

Flick two fingers right to go back, left to go forward, anywhere on the pad. Moving them sideways more slowly scrolls.

On Linux the browser knows whether the page can still scroll sideways, and goes back only when it can't. On a Mac the
trackpad acts as a mouse and is never told what is under the pointer, so it goes by speed. In a recorded session,
sideways scrolls peaked at 80–100 mm/s and page flicks at 320 mm/s or more; the line is at 200 mm/s. A hard flick over
a wide table therefore changes the page too. To move the line, set `DIGITIZER_PAGE_SWIPE_SPEED`.

## Tuning

Every setting lives in
[`keyboards/ploopyco/pavonis/keymaps/macos/config.h`](keyboards/ploopyco/pavonis/keymaps/macos/config.h), with a comment
explaining each one. After changing a setting, [build](#build-it-yourself) and [flash](#install) again. The ones you're
most likely to change:

| Setting                             | Default     | Change it when                                                    |
| ----------------------------------- | ----------- | ----------------------------------------------------------------- |
| `DIGITIZER_FORCE_CLICK_PCT`         | 28          | press-click too hard → lower; light touches click → raise         |
| `DIGITIZER_MOUSE_POINTER_SCALE_PCT` | 55          | pointer range too slow/fast even with the macOS slider            |
| `ONE_EURO_MINCUTOFF`                | 1.0         | cursor wiggles at rest → lower                                    |
| `ONE_EURO_BETA`                     | 0.01        | cursor lags on fast moves → raise                                 |
| `DIGITIZER_SCROLL_DIVISOR`          | 27          | slow scrolling too fast → raise, too slow → lower                 |
| `DIGITIZER_SCROLL_ACCEL_MAX`        | 4           | fast flicks go too far → lower; not far enough → raise (1 = off)  |
| `DIGITIZER_COAST_FRICTION_PER_MS`   | 3           | momentum runs too long → raise                                    |
| `DIGITIZER_DRAG_LOCK_MS`            | 600         | drag drops before you touch again → raise; drops too late → lower |
| `DIGITIZER_MOUSE_SWIPE_DISTANCE`    | 300         | swipes fire by accident → raise                                   |
| `DIGITIZER_PAGE_SWIPE_SPEED`        | 20000       | sideways scrolls change the page → raise; flicks don't → lower    |
| `MXT_GAIN`                          | 11 (Ploopy) | dry fingers miss, or two fingers read as one → raise by 1–2       |

## Build it yourself

You need git and Docker, with Docker running. Docker runs QMK's official build tools in a container, so you don't have
to install QMK or a compiler.

```sh
./build.sh              # -> build/ploopyco_pavonis_macos.uf2
./build.sh macos_debug  # same, with the diagnostic log on
```

The argument is the keymap to build; with none, `build.sh` builds `macos`. The script downloads the firmware source at
a fixed version and applies `patches/`. It then builds in QMK's container (`ghcr.io/qmk/qmk_cli`). The first build
takes a few minutes because of the download; later builds are quicker. Each build keeps the one before it: the previous
`.uf2` moves to `build/YYYY/mm/dd/`, with the time it was built added to its name
(`ploopyco_pavonis_macos_14-05-09.uf2`). If you push this repo to GitHub, the included workflow builds the `.uf2` and
publishes it as a release.

## Troubleshooting

Phantom jumps or clicks that come and go can come from electrical noise. The sensor works by detecting tiny electrical
changes, so third-party USB-C chargers without a ground pin, and phones charging nearby, disturb it. Remove the source,
then unplug the trackpad and plug it back in without touching the pad, so the sensor recalibrates.

If two close fingers act as one, spread them a few millimeters apart. If that happens a lot, try a higher `MXT_GAIN`.

### Reporting a bug, or tuning for your fingers

The diagnostic build, `macos_debug`, is the normal firmware plus a log of what the trackpad sees and does. It sends the
log over USB, and a script on the Mac saves it to a file. The log has three kinds of line:

- Gesture lines: each touch, tap decision and press (`TAPJ ...`, `FRC press ... light=..`), so you can see each touch's
  light level and how hard you pressed. Three-finger gestures log `SWIPE gate` (whether the third finger counted), then
  either `SWIPE left/right/up/down`, or `SWIPE miss` with the distance traveled. Two-finger page swipes log
  `PAGE left/right` with the speed (`v=`), or `PAGE miss slow` when the movement was too slow and stayed a scroll.
  `PAGE return ignored` is the hand swinging back right after a flick. In `ST` lines,
  `clk=1` means the gesture sent scrolling, not a click. `TAPJ ... stopped coast` is a touch that only stopped a
  gliding page.
- Host state (`DBG` lines): the USB connection state and which operating system the trackpad thinks it's plugged into.
  They also say whether it's acting as a mouse (`mode=mouse`, what macOS needs) or as a Precision Touchpad (`mode=ptp`,
  which macOS ignores). A line is written whenever any of these changes, and every 10 seconds, with the time the
  firmware was built.
- What the Mac received (`HID` lines): every change in the mouse buttons the trackpad sent, and every keyboard shortcut
  a gesture sent (`HID key mods=.. keys=..`). `HID btn 0x00->0x01` is a left press, `0x02` right, and back to `0x00` a
  release. If the Mac clicked and there's no `HID btn` line, the click didn't come from the trackpad.

#### 1. Flash the diagnostic build

Run `./build.sh macos_debug` (on any computer with Docker) to get `build/ploopyco_pavonis_macos_debug.uf2`, then flash
it as in [Install](#install).

`./build.sh macos_debug_noclick` builds the same thing with press-to-click turned off. To check whether a problem
depends on press-to-click, record the same gestures on both builds and compare the logs.

#### 2. Record a log on the Mac

In Terminal, from the folder you cloned this repo into:

```sh
tools/macos-debug.sh
```

The first run sets up a Python environment in `~/.cache/ploopy-debug-venv`. It needs the `python3` that comes with
Xcode's Command Line Tools; if you don't have them, run `xcode-select --install` first. The script saves the log to
`logs/session-<date>-<time>.log` and shows it as it goes. Reproduce the problem, then press Ctrl-C to stop. To choose
the file name yourself, pass it: `tools/macos-debug.sh bug.log`.

The log starts with your macOS version, the trackpad's USB details and the Mac's pointer and scroll settings. It also
lists any running apps that change mouse input, such as Karabiner or BetterTouchTool. After that, each line begins with
the milliseconds since the capture started:

```text
# capture started 2026-12-09 17:02:11 -0600
# macOS 15.2 (24C101) arm64
   1203.4 # 17:02:12 connected
   1203.6 # 17:02:12   hid usage_page=0xFF31 usage=0x74 interface=2 product='Ploopy Pavonis Trackpad'
   1410.2 DBG beat up=48210 usb=configured os=macos mode=mouse trace=1 built="Dec  9 2026 16:40:02"
   2950.8 TAPJ lift tc=1 sc=0 dur=96 pe=0 -> tap
   2951.0 HID btn 0x00->0x01 t=49751
```

On Linux or Windows, run the same reader directly: `pip install hidapi`, then `python3 tools/console.py session.log`.

#### 3. Read it

- `mode=ptp` on the Mac: the trackpad is still in the mode the last Linux or Windows computer chose, so macOS ignores
  it.
- `# disconnected`, then `# connected`, with `up=` starting again near 0: a KVM switch or replug restarted the trackpad,
  which is normal. It then starts in mouse mode for the new computer. If `up=` keeps counting instead, the trackpad
  didn't restart.
- A swipe did nothing:
  - no `SWIPE gate`: the trackpad never saw three fingers held for 40 ms;
  - `SWIPE gate ... from_start=0`: the third finger arrived more than 200 ms after the others;
  - `SWIPE miss lift` or `SWIPE miss timeout`: the fingers didn't travel `need=` units within `within=` of a straight
    line;
  - `SWIPE dropped`: the trackpad thinks it's plugged into Linux or Windows;
  - `SWIPE left/right/up/down`, but the Mac didn't switch: macOS ignored the shortcut.
- `os=` is wrong: the trackpad guessed the wrong operating system, which is common through KVM switches. Three-finger
  swipes are turned off when it thinks it's plugged into Linux or Windows.
- `# console found but could not be opened`: another app, such as QMK Toolbox, is already reading the log. Quit it.

Attach the `.log` file to your bug report. Afterwards, flash the normal build again, because logging makes the pointer
slightly less smooth.

## Credits and license

- [Ploopy](https://github.com/ploopyco/trackpad): the hardware and its open-source design.
- [George Norton](https://github.com/george-norton/qmk_firmware): QMK's trackpad (digitizer) support, the sensor driver
  and Pavonis board support.
- [Vuk Vukovic](https://github.com/vukvukovich/qmk-trackpad-macos): the macOS mouse-mode engine (filtering, pixel
  scroll, momentum, gestures).

The firmware is GPL-2.0-or-later, inherited from QMK. The stock firmware in `stock/` is Ploopy's, redistributed under
GPLv3.
