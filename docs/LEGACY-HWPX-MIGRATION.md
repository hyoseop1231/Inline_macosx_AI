# Legacy HWPX → rhwp-mcp 마이그레이션 매핑

**상태:** Active (Phase A + C 완료, 2026-04-23) · **적용 범위:** `Services/HWPX/`, `Services/HWPBridge/`, `rhwp-mcp/src/`

## 대원칙

- **rhwp 엔진 (Rust + WASM) 이 .hwp/.hwpx 편집의 단일 진실 소스**
- **rhwp-mcp** (TS) 가 엔진 위의 MCP 서버 + 상위 의미 tool (`rhwp_apply_edit`) 제공
- 모든 consumer (Claude Code / OpenClaw / Swift InlineAI / CLI) 는 **동일한 상위 의미론** 을 공유
- Swift 쪽 planner 들은 TS 포팅 이전의 **legacy** 이며 `HWPXMCPBridgeService` 의 hwpx-mcp 경로가 은퇴하는 시점에 제거

## 파일 매핑

| Legacy Swift (`Services/HWPX/`) | Canonical (`rhwp-mcp/`) | 상태 |
|---|---|---|
| `HWPDocumentSelectionResolver.swift` | `src/planner/selection-resolver.ts` | **TS 가 정본**, Swift 는 hwpx-mcp 경로에서만 사용 |
| `HWPDocumentEditPlanner` (같은 파일) | `src/planner/mutation-planner.ts` 내 `buildEditPlan` | TS 가 정본 |
| `HWPDocumentMutationPlanner.swift` | `src/planner/mutation-planner.ts` 내 `plan` + `buildActions` | TS 가 정본 |
| `HWPDocumentReplacementPlanner.swift` | (통합) — `replaceText` MutationAction 단일 fallback | rhwp 엔진이 run 보존 책임 |
| `HWPDocumentScanner.swift` | 부분 포팅 — `rhwp_list_paragraphs` + `rhwp_list_tables` + `rhwp_list_fields` 로 분해 | heading 휴리스틱은 Swift 측 유지 (후속 TS 포팅 대상) |
| `HWPXMCPBridgeService.swift` | `Services/HWPBridge/RhwpMcpBridgeService.swift` + `rhwp-mcp` tool 전체 | rhwp #196 해소 시까지 .hwpx **쓰기** 폴백 전용 |

## 의미론 매핑 (편집 intent)

Swift `HWPXDirectEditing.applyEdit(intent, reference, text, context)` 가 취하던 내부 분기를 모두 `rhwp_apply_edit` 가 대체:

| Swift intent | rhwp-mcp tool 내부 처리 |
|---|---|
| `.replaceSelection` | SelectionResolver 5단계 매칭 → `rhwp_replace_text(all=true 강제 — rhwp#replaceText 우회)` |
| `.insertBefore` | anchor 해석 → `rhwp_insert_paragraph(paraIdx = anchor.paraIdx, splitAfter=true)` |
| `.insertAfter` | `rhwp_insert_paragraph(paraIdx = anchor.paraIdx + 1, splitAfter=true)` |
| `.deleteSelection` | 대상 block.text 로 `rhwp_replace_text("", all=true)` 폴백 (엔진 paragraph-delete 미노출) |
| `.appendToSection` | section last → paraIdx = last - 1 로 **graceful degrade** (rhwp WASM paraIdx=count 거부). 응답 `degradedAppend: true` 로 consumer 고지 |

## 추가된 상위 intent (Swift 에는 없던 것)

rhwp-mcp 가 Swift 를 넘어 LLM agent 에게 **단일 entry 로 모든 편집** 을 제공하도록 확장됨 (Phase C):

| rhwp_apply_edit intent | 내부 tool | 용도 |
|---|---|---|
| `setTableCell` | `rhwp_list_tables` (colCount 자동 해석) → `rhwp_set_table_cell` | 표 셀 편집 |
| `setField` | `rhwp_set_field` | 양식 필드 설정 |
| `getField` | `rhwp_get_field` (엔진 응답 JSON unwrap) | 양식 필드 조회 |

## 엔진 한계 (현재 drafts/upstream-issue-rhwp-replaceText.md 참조)

- `rhwp_replace_text(all: false)` WASM 크래시 → `all: true` 강제
- `rhwp_insert_paragraph(paraIdx = count)` 거부 → `appendToSection` 은 last 직전 삽입으로 degrade
- paragraph-delete WASM API 부재 → `deleteSelection` 은 `replaceText("")` 폴백
- `rhwp_set_field` 후 save·re-open 시 field value 유실 (persistence 버그 의심)
- `rhwp_run_action` 이 "not bridged" (HwpCtrl 비노출) → 312 Action registry 접근 불가

위 이슈들이 해소되면:
1. `rhwp-mcp/src/tools/apply-edit.ts` 의 `forcedAll` / `degradedAppend` 제거
2. `Services/HWPBridge/RhwpMcpBridgeService.swift` 의 임시 워크어라운드 제거
3. `Services/HWPX/*` 4 파일 완전 삭제
4. `HWPXMCPBridgeService.swift` 삭제 (.hwpx 쓰기도 rhwp 가 커버)

## consumer 접근 경로

| Consumer | 진입점 | 현 상태 |
|---|---|---|
| **Claude Code** | `~/.mcp.json` 의 `rhwp-mcp` 엔트리 (이번 세션 추가) | 다음 Claude Code 재시작부터 `mcp__rhwp-mcp__*` tools 사용 가능 |
| **OpenClaw / 기타 MCP client** | `~/.mcporter/mcporter.json` 의 `rhwp-mcp` (18/18 healthy, 16 tools) | 즉시 사용 가능 |
| **쉘 / CI / 스크립트** | `rhwp` CLI (rhwp-mcp/dist/cli.js) — `info/pages/list/replace/insert/export/edit-intent` | 7 서브커맨드 동작 검증 완료 |
| **InlineAI macOS** | `HwpBridgeRouter` → `RhwpMcpBridgeService.applyEdit` → `rhwp_apply_edit` tool | Phase C 편평화 후 switch 5-case 제거, 1줄 위임 |

## 검증 체크리스트 (2026-04-23 스냅샷)

- `rhwp-mcp` typecheck · build 0-error, `pnpm test` **28/28 passed** (기존 11 + planner 단위 17)
- MCP JSON-RPC 왕복 5 intent (paragraph 4 + setField same-session) 전부 PASS
- CLI edit-intent 3 intent PASS
- Swift `swiftpm.sh build` 0-error (106 units)
- Swift headless smoke (`--rhwp-smoke`) VERDICT PASS (apply_edit 위임 경로)
- Swift router table-driven `--router-tests` 20/20 PASS
- `RhwpMcpBridgeService.swift` 969 → 913 LOC (switch 5-case 제거 + 죽은 helper 4개 + unused error case 3개 정리)
