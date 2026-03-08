# Release Checklist

Use this before tagging or shipping a build.

## Code and Test Gate

- Run `./scripts/swiftpm.sh test`
- Confirm the result is green for the full suite
- Confirm there are no new compiler warnings
- Review changed files for accidental debug code or local paths

## Product Gate

- Complete the scenarios in [SMOKE_CHECKLIST.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/SMOKE_CHECKLIST.md)
- Verify Hancom structured `replace`, `insert`, `delete`, and `undo`
- Verify generic AX injection and clipboard fallback
- Verify reference handoff still reaches the popup
- Verify Diagnostics tab can refresh, copy, export, and clear

## Configuration Gate

- Accessibility permission prompt still works on a fresh machine
- Claude API key save/delete/test connection works
- MCP command override works
- MCP auto-detection still resolves local server paths when configured paths are absent
- document path hint and search roots still resolve a sample HWPX file

## UI Gate

- popup opens near the caret or selected text
- popup stays readable across `ready`, `streaming`, `completed`, and `applied`
- popup repositions correctly after resize
- Settings window opens once and preserves position
- Diagnostics tab layout is usable at minimum window size

## Diagnostics Gate

- `Application Support/InlineAI/Diagnostics/accessibility-captures.jsonl` is created
- JSONL export contains geometry metadata only
- diagnostics do not contain selected user text
- menu bar diagnostics copy action works

## Documentation Gate

- [README.md](/Users/hyoseop1231/Development/Inline_macosx_AI/README.md) matches actual product scope
- [ARCHITECTURE.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/ARCHITECTURE.md) matches the current module split
- operational notes for HWP/HWPX MCP setup are current

## Packaging Gate

- app launches from a clean build
- menu bar icon appears correctly
- app still runs as `LSUIElement`
- version, changelog, and release notes are updated if you are cutting a distributable build
