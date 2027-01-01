# blood-knuckle

[![Tests](https://github.com/JustAGuy3103/blood-knuckle/actions/workflows/test.yml/badge.svg)](https://github.com/JustAGuy3103/blood-knuckle/actions/workflows/test.yml)

Control the mouse, keyboard and screen from [Blood](https://github.com/anomalyco/blood), inspired by
Python's [PyAutoGUI](https://github.com/asweigart/pyautogui). It speaks to the X11 desktop directly:
no C code and nothing extra to install.

```blood
let d = knuckle.Desktop.open()?
defer knuckle.Desktop.close(move d)

d.move_to(300, 200)?
d.click(.Left)?
d.type_text("Hello, Wörld! 🙂")?
d.hotkey(["ctrl", "s"])?

if d.find(picture_of_the_ok_button, 10)? is .Some(place) {
    let center = place.center()
    d.move_to(center.x, center.y)?
    d.click(.Left)?
}
```

> **Linux with X11 only.** On a Wayland desktop it reaches at most programs that still use X11.
> Windows and macOS are not supported. Blood itself is pre-alpha.

## Stopping a program

Push the mouse into a corner of the screen. Every mouse and keyboard action then fails with
`ErrorKind.FailSafe`. Set `d.fail_safe = false` to turn this off.

## What it can do

| | |
|---|---|
| Mouse | `position` `move_to` `move_by` `glide_to` `click` `double_click` `button_down` `button_up` `drag_to` `scroll` `scroll_sideways` |
| Keyboard | `type_text` `press` `hotkey` `key_down` `key_up` |
| Screen | `size` `screenshot` `screenshot_of` `pixel` `find` `wait_for` |

`type_text` follows the active keyboard layout. For characters the layout lacks, it gives a spare key
that meaning for a moment and then takes it away again. `find` compares pixels, so a picture must have
the same size as on the screen.

## Add it to a project

```sh
blood pkg add github:JustAGuy3103/blood-knuckle --name knuckle --tag v0.1.0 --path lib --caps Clock,Env,Fs --allow-ffi
```

Your own `package.blood` also needs `caps: [.Env, .Fs, .Clock]` and `ffi: Ffi {}`. The library opens a
socket to the desktop, reads your login file for it and waits between keys.

## Command line

Needs Blood 0.0.30 and Clang 16 or newer.

```sh
mkdir -p build && blood build knuckle_cli.main -o build/knuckle
./build/knuckle move 300 200
./build/knuckle click --double
./build/knuckle type "Hello"
./build/knuckle hotkey ctrl shift t
./build/knuckle screenshot screen.png
./build/knuckle find button.png          # prints the center; exit code 1 when it is not there
./build/knuckle --help
```

## Changing it

| To change | Edit |
|---|---|
| Add a key name | one line in `lib/keys.blood` |
| Mouse, keyboard or screen functions | `lib/mouse.blood`, `lib/keyboard.blood`, `lib/screen.blood` |
| How X11 is spoken | `lib/x11/`; `protocol.blood` holds every message |
| Support another system | a new folder beside `lib/x11/` with the same functions as `X11`, chosen in `lib/desktop.blood` |
| Commands | `cli/main.blood` (arguments) and `cli/run.blood` (what they do) |
| Release a new version | `version` in both `package.blood` files and in `cli/main.blood`, `--tag` in this file, and an entry in `CHANGELOG.md` |
| Move to a new Blood version | `toolchain` in `workspace.blood`, then `blood pkg update` and `blood rewrite --to X.Y.Z` |

## Tests

```sh
blood check && blood lint && blood test
scripts/test-desktop.sh
```

`blood test` never touches a desktop. `scripts/test-desktop.sh` starts its own invisible X server and
lets other programs check that clicks, keys and screenshots are right. It needs Xvfb, xauth, xdotool,
xterm, ImageMagick and the usual X11 tools. GitHub runs all of this on every push and pull request.

## Changes

[CHANGELOG.md](CHANGELOG.md) lists what changed in each version and what does not work.

## License

[MIT](LICENSE)
