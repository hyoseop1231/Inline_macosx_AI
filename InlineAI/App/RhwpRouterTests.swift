import Foundation

// @MX:NOTE: RhwpRouterTests — Stage 7 table-driven routing tests as a headless subcommand.
// @MX:REASON: Swift Testing framework link 이슈로 `swiftpm.sh test` 의 discovery 경로가 깨져 있어
// RhwpSmokeRunner 와 동일한 CLI 서브커맨드 패턴으로 실행 (`--router-tests`).
// @MX:TODO: Swift Testing discovery 복구 후 XCTest/Swift Testing 으로 이관 검토.

enum RhwpRouterTests {
    private static let flag = "--router-tests"

    private struct Case {
        let name: String
        let windowTitle: String?
        let rhwpEnabled: Bool?
        let allowHwpxWrite: Bool?
        let preferUnknown: Bool?
        let mode: HwpBridgeRouter.RouteMode
        let expected: RoutingDecision
    }

    static func shouldRun() -> Bool {
        CommandLine.arguments.contains(flag)
    }

    static func run() async -> Int32 {
        print("[router-tests] start")

        // UserDefaults 원본값 보존 (테스트 후 복원)
        let knobKeys = [
            "rhwpBridgeEnabled",
            "rhwpAllowHwpxWrite",
            "rhwpPreferWhenUnknown",
        ]
        let backup = knobKeys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
        defer {
            for (key, value) in backup {
                if let value {
                    UserDefaults.standard.set(value, forKey: key)
                } else {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
        }

        let cases: [Case] = [
            // write × .hwp
            Case(name: "write .hwp defaults → rhwp",
                 windowTitle: "biz_plan.hwp",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .rhwp),
            Case(name: "write .hwp rhwpEnabled=false → hwpx (feature off)",
                 windowTitle: "biz_plan.hwp",
                 rhwpEnabled: false, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),

            // write × .hwpx
            Case(name: "write .hwpx defaults → hwpx (rhwp #196)",
                 windowTitle: "plan.hwpx",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),
            Case(name: "write .hwpx allowHwpxWrite=true → rhwp (실험)",
                 windowTitle: "plan.hwpx",
                 rhwpEnabled: true, allowHwpxWrite: true, preferUnknown: false,
                 mode: .write, expected: .rhwp),
            Case(name: "write .hwpx rhwpEnabled=false → hwpx",
                 windowTitle: "plan.hwpx",
                 rhwpEnabled: false, allowHwpxWrite: true, preferUnknown: false,
                 mode: .write, expected: .hwpx),

            // write × unknown
            Case(name: "write unknown → hwpx (폴백)",
                 windowTitle: "untitled.txt",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),
            Case(name: "write unknown preferUnknown=true → rhwp",
                 windowTitle: "untitled.txt",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: true,
                 mode: .write, expected: .rhwp),
            Case(name: "write nil title → hwpx (unknown 폴백)",
                 windowTitle: nil,
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),

            // read × .hwp
            Case(name: "read .hwp defaults → rhwp",
                 windowTitle: "biz_plan.hwp",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .read, expected: .rhwp),
            Case(name: "read .hwp rhwpEnabled=false → hwpx",
                 windowTitle: "biz_plan.hwp",
                 rhwpEnabled: false, allowHwpxWrite: false, preferUnknown: false,
                 mode: .read, expected: .hwpx),

            // read × .hwpx
            Case(name: "read .hwpx defaults → rhwp (읽기 허용)",
                 windowTitle: "plan.hwpx",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .read, expected: .rhwp),
            Case(name: "read .hwpx rhwpEnabled=false → hwpx",
                 windowTitle: "plan.hwpx",
                 rhwpEnabled: false, allowHwpxWrite: false, preferUnknown: false,
                 mode: .read, expected: .hwpx),

            // read × unknown
            Case(name: "read unknown → hwpx (폴백)",
                 windowTitle: "untitled.txt",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .read, expected: .hwpx),
            Case(name: "read unknown preferUnknown=true → rhwp",
                 windowTitle: "untitled.txt",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: true,
                 mode: .read, expected: .rhwp),

            // 포맷 감지 엣지 케이스
            Case(name: "uppercase .HWP 은 감지 → rhwp",
                 windowTitle: "Report.HWP",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .rhwp),
            Case(name: "uppercase .HWPX 은 hwpx 로",
                 windowTitle: "Report.HWPX",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),
            Case(name: "절대경로 내 .hwp 추출 → rhwp",
                 windowTitle: "/Users/me/Desktop/plan.hwp",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .rhwp),
            Case(name: "제목에 .hwpx .hwp 둘 다 → hwpx 우선 감지 (.hwp 쓰기 금지)",
                 windowTitle: "doc.hwpx vs doc.hwp",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),
            Case(name: "제목에 .hwpx 과 .hwp 둘 다 (read) → rhwp (둘 다 rhwp 읽기)",
                 windowTitle: "doc.hwpx vs doc.hwp",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .read, expected: .rhwp),
            Case(name: "empty title → unknown → hwpx (폴백)",
                 windowTitle: "",
                 rhwpEnabled: true, allowHwpxWrite: false, preferUnknown: false,
                 mode: .write, expected: .hwpx),
        ]

        var pass = 0
        var fail = 0

        for (idx, testCase) in cases.enumerated() {
            applyKnob("rhwpBridgeEnabled", testCase.rhwpEnabled)
            applyKnob("rhwpAllowHwpxWrite", testCase.allowHwpxWrite)
            applyKnob("rhwpPreferWhenUnknown", testCase.preferUnknown)

            let router = HwpBridgeRouter()
            let context = AppContext(
                bundleID: "com.hyoseopkim.inline-ai.test",
                processID: 0,
                windowTitle: testCase.windowTitle
            )
            let actual = await router.debugRoute(context: context, mode: testCase.mode)

            if actual == testCase.expected {
                print("[router-tests] [\(idx + 1)/\(cases.count)] PASS \(testCase.name) — \(actual.rawValue)")
                pass += 1
            } else {
                print("[router-tests] [\(idx + 1)/\(cases.count)] FAIL \(testCase.name) — expected \(testCase.expected.rawValue), got \(actual.rawValue)")
                fail += 1
            }
        }

        print("[router-tests] DONE pass=\(pass) fail=\(fail) total=\(cases.count)")
        return fail == 0 ? 0 : 1
    }

    private static func applyKnob(_ key: String, _ value: Bool?) {
        if let value {
            UserDefaults.standard.set(value, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
