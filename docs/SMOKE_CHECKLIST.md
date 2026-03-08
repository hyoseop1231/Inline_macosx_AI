# Smoke Checklist

Use this checklist before calling the build stable for day-to-day use.

## Environment

- macOS Accessibility permission is granted
- Claude API key is configured in Settings
- `hwpx-mcp` is installed or an explicit MCP command is configured
- A sample `.hwpx` document is available

## Scenario 1: Generic App Rewrite

Target: TextEdit or Notes

1. Select a sentence.
2. Press `Cmd+Shift+I`.
3. Confirm the popup opens near the caret or selection.
4. Run `Rewrite`.
5. Accept the result.

Expected:

- streaming text appears in the popup
- popup stays aligned after content size changes
- accepted result is injected back into the original app
- a new item appears in `Recent Transformations`

## Scenario 2: Generic App Fallback Injection

Target: an app where AX write is likely to fail

1. Select text.
2. Invoke the popup.
3. Generate a result.
4. Accept it.

Expected:

- clipboard fallback injects into the original source app
- popup closes after successful generic injection
- transformation is recorded in history

## Scenario 3: HWP/HWPX Replace

Target: Hancom HWP/HWPX plain paragraph

1. Select a paragraph.
2. Invoke the popup.
3. Run `Rewrite`.
4. Verify the structured preview shows the target block and section path.
5. Accept.

Expected:

- MCP structured replace runs instead of generic injection
- popup remains in applied state with `Undo`
- the document changes in place
- `Undo` restores the original paragraph

## Scenario 4: HWP/HWPX Insert

Target: Hancom HWP/HWPX section body

1. Select a paragraph or place the cursor in the target section.
2. Invoke an insert-oriented command.
3. Generate the result.
4. Accept.

Expected:

- preview indicates `insertBefore`, `insertAfter`, or `appendToSection`
- inserted paragraph appears in the intended location
- `Undo` removes the inserted content

## Scenario 5: HWP/HWPX Delete

Target: Hancom HWP/HWPX removable paragraph

1. Select the target paragraph.
2. Invoke the popup.
3. Trigger delete flow.

Expected:

- the targeted block is removed through structured edit
- no generic transformation history record is added for direct delete
- `Undo` restores the deleted block

## Scenario 6: Reference-Aware Rewrite

1. Import a reference document in the Reference Library.
2. Send a reference handoff into the popup.
3. Run a rewrite with the reference attached.

Expected:

- popup indicates reference-aware context
- generated output reflects the imported source material
- replay from structured audit does not incorrectly promote `currentSelectionOnly` into reference-aware mode

## Scenario 7: Accessibility Diagnostics

1. Open Settings > Diagnostics.
2. In Hancom, move the caret and make several selections.
3. Refresh diagnostics.
4. Copy recent diagnostics.
5. Export JSONL.

Expected:

- recent diagnostics list updates
- entries include source app, status, and geometry metadata
- exported file contains JSONL records
- captured user text does not appear in diagnostics

## Scenario 8: Popup Layout Stability

1. Open the popup.
2. Let the popup move through `ready`, `streaming`, `completed`, and `applied`.
3. Manually resize the popup.
4. Retry another command.

Expected:

- auto-size works before manual resize
- popup repositions after content growth
- manual resize disables auto-size for that session
- a fresh popup session resets to managed sizing
