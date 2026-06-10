# Changelog

## Unreleased

### 2026-06-10 — 완성 라운드

- 테스트 인프라 복구: Swift Testing 브릿지 재포함 (CLT→풀 Xcode 전환) — `swift test` 0건 침묵 사망 → **374 tests / 40 suites green**
- `scripts/make_app.sh` 신설 — release 빌드 → InlineAI.app 번들 조립 → ad-hoc 서명 → 검증. /Applications 설치 지원
- Claude API base URL/모델 설정화 (`claudeAPIBaseURL`/`claudeModel`) — anthropic 프로토콜 로컬 프록시 사용 시 API 키 불필요. Settings API 탭에 Endpoint Override 섹션
- 기본 모델 claude-sonnet-4-20250514 → claude-sonnet-4-6
- rhwp-mcp 엔진 0.7.15 호환 검증 — `--router-tests` 20/20, `--rhwp-smoke` PASS (scan 43블록 → replaceSelection → CFB magic 유지)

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
