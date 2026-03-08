# Architecture

## Product Shape

`InlineAI` now sits between a general macOS popup transformer and a Hancom-focused structured document editor.

The popup is still the user entry point, but the main technical value now comes from:

1. document-aware HWP/HWPX editing
2. reference-aware prompt construction
3. structured edit audit and undo
4. runtime diagnostics for real Accessibility behavior

## Top-Level Subsystems

### 1. Popup Workflow

Primary files:

- [InlinePopupViewModel.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/InlinePopupViewModel.swift)
- [InlinePopupViewModel+Workflow.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/InlinePopupViewModel+Workflow.swift)
- [InlinePopupViewModel+ReferenceContext.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/InlinePopupViewModel+ReferenceContext.swift)
- [InlinePopupViewModel+StructuredAudit.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/InlinePopupViewModel+StructuredAudit.swift)
- [InlinePopupPromptBuilder.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/InlinePopupPromptBuilder.swift)
- [InlinePopupView.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/InlinePopupView.swift)
- [PopupPositioner.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/InlinePopup/PopupPositioner.swift)

Responsibilities:

- selection activation and popup lifecycle
- task mode and prompt assembly
- streaming AI result state
- structured edit preview and apply flow
- export, dismiss, retry, reject, and undo
- caret-anchored placement and auto-sizing

### 2. Text Capture and Generic Injection

Primary files:

- [AccessibilityService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/TextCapture/AccessibilityService.swift)
- [ClipboardCaptureService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/TextCapture/ClipboardCaptureService.swift)
- [TextInjectionService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/TextInjection/TextInjectionService.swift)
- [ClipboardInjectionService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/TextInjection/ClipboardInjectionService.swift)
- [TextSelection.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Models/TextSelection.swift)

Responsibilities:

- AX-based selected text capture
- clipboard fallback capture for incompatible apps
- runtime selection geometry capture
- direct AX injection
- clipboard paste fallback with source-app reactivation

### 3. HWP/HWPX Structured Editing

Primary files:

- [HWPXMCPBridgeService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPXMCPBridgeService.swift)
- [HWPDocumentScanner.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPDocumentScanner.swift)
- [HWPDocumentIndex.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Models/HWPDocumentIndex.swift)
- [HWPDocumentSelectionResolver.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPDocumentSelectionResolver.swift)
- [HWPDocumentRuntimeAnchorResolver.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPDocumentRuntimeAnchorResolver.swift)
- [HWPDocumentReplacementPlanner.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPDocumentReplacementPlanner.swift)
- [HWPDocumentMutationPlanner.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPDocumentMutationPlanner.swift)
- [HWPDocumentEditPreviewBuilder.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/HWPX/HWPDocumentEditPreviewBuilder.swift)

Responsibilities:

- scan HWP/HWPX documents into block snapshots
- build block index and section path context
- map runtime selection into document anchors
- build structured edit plans
- execute `replace`, `insert`, `delete`, `append`
- preserve styles where available
- undo the last structured edit

### 4. Reference Library and Handoff

Primary files:

- [ReferenceLibraryViewModel.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/ReferenceLibrary/ReferenceLibraryViewModel.swift)
- [ReferenceVaultService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/ReferenceVaultService.swift)
- [ReferenceChunkingService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/ReferenceChunkingService.swift)
- [ReferenceRankingService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/ReferenceRankingService.swift)
- [PendingReferenceHandoffService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/PendingReferenceHandoffService.swift)

Responsibilities:

- import external documents
- chunk and rank reference text
- attach reference context to popup sessions
- support reference-aware rewrite flows

### 5. History, Audit, Export, Diagnostics

Primary files:

- [TransformationHistoryService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/TransformationHistoryService.swift)
- [StructuredEditAuditService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/StructuredEditAuditService.swift)
- [PopupResultExportService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/PopupResultExportService.swift)
- [AccessibilityCaptureDiagnosticsService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/AccessibilityCaptureDiagnosticsService.swift)
- [MenuBarController+History.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/MenuBar/MenuBarController+History.swift)
- [MenuBarController+Diagnostics.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/MenuBar/MenuBarController+Diagnostics.swift)

Responsibilities:

- recent transformation history
- structured edit audit record and replay
- popup result export
- Accessibility capture diagnostics
- menu bar operational visibility

## Runtime Flow

1. Capture selection from Accessibility or clipboard fallback.
2. Capture runtime selection range, bounds, and popup anchor geometry.
3. Detect source context and HWP/HWPX routing.
4. For HWP/HWPX, scan the document and resolve a structured selection reference.
5. Merge template, task mode, document context, and optional reference chunks.
6. Stream the AI result into the popup.
7. Build a structured edit preview when enough document context is available.
8. Apply through MCP structured edit or generic AX/clipboard injection.
9. Record history, structured audits, and accessibility diagnostics.

## Diagnostics Flow

Diagnostics are meant for real Hancom runtime verification, not generic telemetry.

- source: [AccessibilityService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/TextCapture/AccessibilityService.swift)
- storage: [AccessibilityCaptureDiagnosticsService.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Services/History/AccessibilityCaptureDiagnosticsService.swift)
- menu access: [MenuBarController+Diagnostics.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/MenuBar/MenuBarController+Diagnostics.swift)
- settings/export: [DiagnosticsSettingsView.swift](/Users/hyoseop1231/Development/Inline_macosx_AI/InlineAI/Features/Settings/DiagnosticsSettingsView.swift)

Stored fields are limited to geometry and range metadata. Captured user text is intentionally excluded.

## Current Hotspots

The project is in a workable state, but there are still concentration points worth watching:

1. `InlinePopupViewModel` is smaller than before but still the main orchestration hub.
2. Real Hancom runtime behavior still depends on AX attribute availability.
3. Structured HWP/HWPX editing is solid for core flows, but style-heavy documents remain higher risk than plain paragraph edits.

## Validation State

The current baseline after the latest integration work is:

- full regression: `371 tests in 39 suites passed`
- runtime diagnostics available through menu bar and Settings
- structured edit engine verified through unit, workflow, and MCP smoke coverage
