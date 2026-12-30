This is a Blood workspace: `lib` (package `knuckle`) and `cli` (package `knuckle_cli`).

- Everything is in English: code, comments, messages and docs.
- Run `blood guide` for syntax and `blood guide std` for the standard library.
- Run `blood check`, `blood lint`, `blood test` and `scripts/test-desktop.sh` after edits.
- Never test against the desktop someone is using: it moves their mouse and types into their windows.
  Only `scripts/test-desktop.sh` may run the program, on its own invisible X server.
- "Changing it" in `README.md` says which file to edit for which change.
- Only files in `lib/x11/` may know about X11 messages.
- Every mouse and keyboard action calls `guard` first. Releasing a button or key is the exception.
