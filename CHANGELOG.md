# Changelog

## Unreleased

### Added

- HWP/HWPX structured edit pipeline with document scan, block index, anchor resolution, and edit planning
- structured `replace`, `insert`, `delete`, `append`, and `undo` support through `hwpx-mcp`
- reference-aware popup workflow and reference library handoff
- structured edit audit replay
- result export for popup output
- runtime accessibility diagnostics with:
  - menu bar copy and clear
  - Settings diagnostics tab
  - JSONL export
  - session log persistence

### Changed

- popup positioning now prefers caret and trailing-edge geometry
- popup auto-sizes to content until the user manually resizes it
- `InlinePopupViewModel` responsibilities were split across workflow, prompt, reference, and audit files
- project documentation now reflects the current product scope and architecture

### Verified

- full regression baseline: `371 tests in 39 suites passed`
- local build: `./scripts/swiftpm.sh build`
- local environment contains:
  - `Hancom Office HWP.app`
  - local `hwpx-mcp` workspace

### Notes

- direct interactive Hancom GUI smoke still depends on local manual execution of the scenarios in [SMOKE_CHECKLIST.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/SMOKE_CHECKLIST.md)
- MCP live smoke is now bridged into the legacy test runner so it can be included in full SwiftPM test runs when the local fixture exists
