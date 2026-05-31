import XCTest
import SafariCore
@testable import SafariCLI

final class CommandRouterTests: XCTestCase {
    func testParserSupportsEqualsOptions() throws {
        let parsed = try ParsedArguments.parse(["open", "--url=https://example.com", "--new-tab"])

        XCTAssertEqual(parsed.command, "open")
        XCTAssertEqual(parsed.value("url"), "https://example.com")
        XCTAssertTrue(parsed.flag("new-tab"))
    }

    func testClickRequiresExplicitTab() {
        let harness = RouterHarness()

        let code = harness.router.run(["click", "--selector", "#go"])

        XCTAssertEqual(code, 64)
        XCTAssertTrue(harness.stderr.joined(separator: "\n").contains("Missing required --tab"))
    }

    func testTabsJSONUsesStableTabIds() {
        let harness = RouterHarness()
        harness.controller.tabs = [
            SafariTab(
                id: TabID(windowIndex: 1, tabIndex: 1),
                windowIndex: 1,
                tabIndex: 1,
                active: true,
                title: "Example",
                url: "https://example.com"
            )
        ]

        let code = harness.router.run(["tabs", "--json"])

        XCTAssertEqual(code, 0)
        XCTAssertTrue(harness.stdout.joined(separator: "\n").contains(#""id" : "w1t1""#))
    }

    func testTypeCommandPassesClearAndSubmit() {
        let harness = RouterHarness()

        let code = harness.router.run([
            "type",
            "--tab",
            "w1t1",
            "--selector",
            "input[name=q]",
            "--text",
            "hello",
            "--clear",
            "--submit",
        ])

        XCTAssertEqual(code, 0)
        XCTAssertEqual(harness.controller.typed?.tab, TabID(windowIndex: 1, tabIndex: 1))
        XCTAssertEqual(harness.controller.typed?.selector, "input[name=q]")
        XCTAssertEqual(harness.controller.typed?.text, "hello")
        XCTAssertEqual(harness.controller.typed?.clear, true)
        XCTAssertEqual(harness.controller.typed?.submit, true)
    }

    func testWaitRequiresExactlyOneCondition() {
        let harness = RouterHarness()

        let code = harness.router.run([
            "wait",
            "--selector",
            "#ready",
            "--url-contains",
            "example",
        ])

        XCTAssertEqual(code, 64)
        XCTAssertTrue(harness.stderr.joined(separator: "\n").contains("Specify exactly one wait condition"))
    }

    func testScreenshotRejectsTabAndWindowTogether() {
        let harness = RouterHarness()

        let code = harness.router.run([
            "screenshot",
            "--tab",
            "w1t1",
            "--window",
            "1",
            "--output",
            "/tmp/safari.png",
        ])

        XCTAssertEqual(code, 64)
        XCTAssertTrue(harness.stderr.joined(separator: "\n").contains("Use only one of --tab or --window"))
    }
}

private final class RouterHarness {
    let controller = MockController()
    var stdout: [String] = []
    var stderr: [String] = []
    lazy var router = CommandRouter(
        controller: controller,
        stdout: { [weak self] in self?.stdout.append($0) },
        stderr: { [weak self] in self?.stderr.append($0) }
    )
}

private final class MockController: SafariControlling {
    var tabs: [SafariTab] = []
    var typed: (tab: TabID, selector: String, text: String, clear: Bool, submit: Bool)?

    func status() throws -> SafariStatus {
        SafariStatus(installed: true, running: true, automation: "available", javascriptFromAppleEvents: "enabled")
    }

    func listTabs() throws -> [SafariTab] {
        tabs
    }

    func activeTab() throws -> SafariTab {
        if let tab = tabs.first(where: \.active) ?? tabs.first {
            return tab
        }
        return SafariTab(
            id: TabID(windowIndex: 1, tabIndex: 1),
            windowIndex: 1,
            tabIndex: 1,
            active: true,
            title: "Example",
            url: "https://example.com"
        )
    }

    func open(url: String, disposition: OpenDisposition, activate: Bool) throws -> SafariTab? {
        try activeTab()
    }

    func evaluate(tab: TabID, script: String, asJSON: Bool) throws -> String {
        asJSON ? #"{"value":"ok"}"# : "ok"
    }

    func text(tab: TabID?, selector: String?) throws -> ElementText {
        ElementText(selector: selector, text: "text")
    }

    func html(tab: TabID?, selector: String?) throws -> ElementHTML {
        ElementHTML(selector: selector, html: "<html></html>")
    }

    func click(tab: TabID, selector: String) throws -> ActionResult {
        ActionResult(action: "click", tab: tab, success: true, detail: selector)
    }

    func type(
        tab: TabID,
        selector: String,
        text: String,
        clear: Bool,
        submit: Bool
    ) throws -> ActionResult {
        typed = (tab, selector, text, clear, submit)
        return ActionResult(action: "type", tab: tab, success: true, detail: selector)
    }

    func wait(tab: TabID?, condition: WaitCondition, timeout: TimeInterval) throws -> WaitResult {
        WaitResult(condition: condition.label, matched: true, elapsedSeconds: 0)
    }

    func key(tab: TabID, chord: KeyChord) throws -> ActionResult {
        ActionResult(action: "key", tab: tab, success: true, detail: chord.key)
    }

    func navigate(tab: TabID, action: NavigationAction) throws -> ActionResult {
        ActionResult(action: action.rawValue, tab: tab, success: true, detail: nil)
    }

    func closeTab(tab: TabID) throws -> ActionResult {
        ActionResult(action: "close-tab", tab: tab, success: true, detail: nil)
    }

    func screenshot(tab: TabID?, windowIndex: Int?, outputPath: String) throws -> ScreenshotResult {
        ScreenshotResult(output: outputPath, windowIndex: windowIndex ?? tab?.windowIndex ?? 1)
    }
}
