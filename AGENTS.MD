# Agent Instructions

Before making any change, read this file in full.

## Before Writing Any Code
1. Read every file you plan to modify in full and confirm you have read them.
2. Read the relevant sections of `ARCHITECTURE.md` and confirm you understand
   how the piece you are changing fits into the whole.

## Code Rules
- One change at a time. Confirm it compiles before moving to the next.
- Do not change UI layout, styling, or unrelated logic unless explicitly asked.
- Do not change files that are not directly involved in the task.
- If you find a bug while working, note it but do not fix it unless asked.

## UI Rules
- Dark background `#1a1a1a`, cyan accent, flat style.
- No Material defaults, no rounded corners unless they already exist.
- Inter font throughout.
- `SystemMouseCursors.click` on all interactive elements.

## Flutter Rules
- Run `flutter analyze` after every change and fix all errors before finishing.
- All state access goes through Riverpod providers, never `SettingsModel.instance` directly.
- New HTTP calls belong in `LanraragiClient` or `KamiDlClient`, never inline.

## Go Rules
- Name the exact files to read before touching Go code.
- Run `go build ./...` after every change and fix all errors before finishing.

## After Every Change
- Update the relevant sections of `ARCHITECTURE.md` to reflect what changed.
- Do not rewrite sections that were not affected.

## When Things Go Wrong
- Syntax error: read the file again in full, fix only the error.
- Changed too much: revert everything except the specific change asked for.
- Lost context: re-read `ARCHITECTURE.md` and the relevant source files.