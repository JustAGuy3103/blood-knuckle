# Changelog

Newest version first. Each version lists what changed and what does not work.

## Unreleased

### Changed

- The project is pinned to Blood 0.0.30, because that version refuses projects with an older pin. The
  library itself is the same as in 0.1.0.

## 0.1.0 (2026-12-30)

The first release: control the mouse, keyboard and screen of Linux desktops with X11.

### Does not work

- Windows and macOS.
- Wayland desktops. At most programs that still use X11 are reached there.
- Finding a picture that has another size than on the screen.
- Building a checkout of this version with Blood 0.0.30, because of its pin. Use the branch `main`. As a dependency
  (`blood pkg add`) the library works with Blood 0.0.28 and 0.0.30.
