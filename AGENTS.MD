# Agent Instructions

Before making any change, read this file in full.

## Before Writing Any Code
1. Read every file you plan to modify in full and confirm you have read them.
2. Read the relevant sections of `ARCHITECTURE.md` and confirm you understand
   how the piece you are changing fits into the whole.
3. List every file you will modify, every function or widget you will touch,
   and everything adjacent that you will leave alone.

## Code Rules
- One change at a time. Confirm it compiles before moving to the next.
- Do not change files that are not directly involved in the task.
- Do not change UI layout, styling, or unrelated logic unless explicitly asked.
- If a task can be completed without modifying a file, do not touch it.
- If you find a bug while working, note it but do not fix it unless asked.

## UI Rules
- Dark background `#1a1a1a`, cyan accent, flat style.
- No Material defaults, no rounded corners unless they already exist.
- Inter font throughout.
- `SystemMouseCursors.click` on all interactive elements.

## Flutter Rules
- Run `flutter build windows` after every change and fix all errors before
  finishing.
- All state access goes through Riverpod providers, never directly.
- New HTTP calls belong in `LanraragiClient` or `KamiDlClient`, never inline.

## Go Rules
- Read the exact files under `kami-dl/internal/` you plan to modify and list
  the functions you will touch before writing any Go code.
- Run `go build ./...` after every change and fix all errors before finishing.
- Do not change function signatures, exported types, or chi route registration
  in `router.go` unless explicitly asked.

## After Every Change
- Update only the numbered section(s) of `ARCHITECTURE.md` that describe the
  file or behavior you changed.
- Do not rewrite sections that were not affected.

## When Things Go Wrong
- Syntax error: read the file again in full, fix only the error.
- Changed too much: revert everything except the specific change asked for.
- Lost context: re-read `ARCHITECTURE.md` and the relevant source files.

## Confirm Before Finishing
State what you changed, what you did not change, and what you will not change.