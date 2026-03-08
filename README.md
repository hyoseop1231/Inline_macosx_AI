# Inline macOS AI

`InlineAI` is a macOS menu bar app for inline AI-assisted editing, with a strong focus on Hancom HWP/HWPX workflows.

The project started as a system-wide popup transformer. It now includes:

- popup-driven text transformation for general macOS apps
- document-aware HWP/HWPX structured editing via `hwpx-mcp`
- reference-aware prompting for longer source documents
- structured edit audit, undo, export, and accessibility diagnostics

## Current Product Scope

There are two primary modes:

1. General macOS text transformation
   Select text in any app, invoke the global hotkey, stream a Claude result, then inject it back through Accessibility or clipboard fallback.

2. Hancom HWP/HWPX structured editing
   In HWP/HWPX contexts, the app scans the document, resolves block anchors, builds a structured edit plan, and applies `replace`, `insert`, `delete`, or `append` operations through the local MCP bridge before falling back to generic injection.

## Core Capabilities

- Global hotkey activation with `Cmd+Shift+I`
- AX-based selected text capture with clipboard fallback
- Caret-anchored popup positioning with resize-aware reflow
- Claude streaming responses
- Prompt templates for rewrite, summarize, expand, grammar fix, and translation
- HWP/HWPX document scan, anchor resolution, and structured edit preview
- Structured `replace`, `insert`, `delete`, `append`, and `undo`
- Reference library import, chunking, ranking, and popup handoff
- Result export and recent transformation history
- Structured edit audit replay
- Runtime accessibility diagnostics with menu bar copy and settings export

## Architecture Summary

The codebase is organized around four subsystems:

1. Popup workflow
2. HWP/HWPX structured editing
3. Reference library and handoff
4. History, audit, export, and diagnostics

See [ARCHITECTURE.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/ARCHITECTURE.md) for the current module map.

## Runtime Flow

1. Capture selection from Accessibility or clipboard fallback.
2. Resolve app context and runtime selection geometry.
3. If the source is HWP/HWPX, scan the document and resolve a structured selection reference.
4. Merge prompt template, task mode, document context, and optional reference chunks.
5. Stream the AI output into the popup.
6. Build a structured edit preview when possible.
7. Apply through MCP structured edit or generic AX/clipboard injection.
8. Persist history, audit records, and diagnostics.

## Requirements

| Requirement | Minimum |
|---|---|
| macOS | 14.0 |
| Swift | 6 |
| Xcode | 16+ |
| Claude API key | Required |
| Accessibility permission | Required for capture/injection |
| `hwpx-mcp` | Required for direct HWP/HWPX structured edits |

## Setup

### Build

```bash
git clone https://github.com/YOUR_USERNAME/Inline_macosx_AI.git
cd Inline_macosx_AI
open Package.swift
```

Or use SwiftPM directly:

```bash
./scripts/swiftpm.sh build
```

### First Launch

1. Launch the app.
2. Grant Accessibility permission.
3. Open Settings and save the Claude API key.
4. If you want direct HWP/HWPX editing, configure the local MCP server command or let the app auto-detect it.

## HWP/HWPX MCP Notes

Direct HWP/HWPX editing depends on a local MCP server. The app can auto-detect common local `hwpx-mcp` entrypoints or use explicit overrides from Settings.

Settings include:

- MCP command
- MCP arguments
- request timeout
- document path hint
- document search roots

## Diagnostics

The app includes runtime accessibility diagnostics for real Hancom verification.

- Menu bar: `Accessibility Diagnostics`
- Settings: `Diagnostics` tab
- Session log file: `Application Support/InlineAI/Diagnostics/accessibility-captures.jsonl`

The diagnostics log stores geometry and range metadata, not captured user text.

## Testing

Run the full suite with:

```bash
./scripts/swiftpm.sh test
```

Current regression status:

- `371 tests in 39 suites passed`

## Project Docs

- [ARCHITECTURE.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/ARCHITECTURE.md)
- [SMOKE_CHECKLIST.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/SMOKE_CHECKLIST.md)
- [RELEASE_CHECKLIST.md](/Users/hyoseop1231/Development/Inline_macosx_AI/docs/RELEASE_CHECKLIST.md)

## License

MIT
