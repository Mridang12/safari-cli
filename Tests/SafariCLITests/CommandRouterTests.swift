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
        XCTAssertTrue(harness.stdout.joined(separator: "\n").contains(#""id":"w1t1""#))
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
        XCTAssertNil(harness.controller.typed?.element)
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

    func testSnapshotCommandEmitsHandles() {
        let harness = RouterHarness()

        let code = harness.router.run(["snapshot", "--tab", "w1t1", "--json"])

        XCTAssertEqual(code, 0)
        let output = harness.stdout.joined(separator: "\n")
        XCTAssertTrue(output.contains(#""snapshotID":"s1""#))
        XCTAssertTrue(output.contains(#""handle":"e1""#))
    }

    func testFocusCommandActivatesTab() {
        let harness = RouterHarness()

        let code = harness.router.run(["focus", "--tab", "w1t1", "--json"])

        XCTAssertEqual(code, 0)
        XCTAssertEqual(harness.controller.focused, TabID(windowIndex: 1, tabIndex: 1))
        XCTAssertTrue(harness.stdout.joined(separator: "\n").contains(#""id":"w1t1""#))
    }

    func testExpectedURLGuardRunsBeforeAction() {
        let harness = RouterHarness()
        harness.controller.verifyError = SafariError.tabMismatch("wrong tab")

        let code = harness.router.run([
            "snapshot",
            "--tab",
            "w1t1",
            "--expect-url-contains",
            "doordash.com",
            "--json",
        ])

        XCTAssertEqual(code, 1)
        XCTAssertTrue(harness.stderr.joined(separator: "\n").contains(#""error":"tab_mismatch""#))
        XCTAssertEqual(harness.controller.verifyCalls.first?.expectedURLContains, "doordash.com")
    }

    func testClickTextRequiresIndexWhenAmbiguous() {
        let harness = RouterHarness()
        harness.controller.textMatches = [
            SnapshotElement(handle: "e1", role: "button", tag: "button", text: "Book"),
            SnapshotElement(handle: "e2", role: "button", tag: "button", text: "Book"),
        ]

        let code = harness.router.run(["click-text", "--tab", "w1t1", "--text", "Book"])

        XCTAssertEqual(code, 1)
        XCTAssertTrue(harness.stderr.joined(separator: "\n").contains("Retry with --index"))
    }

    func testElementActionPassesHandle() {
        let harness = RouterHarness()

        let code = harness.router.run(["click", "--tab", "w1t1", "--element", "e7"])

        XCTAssertEqual(code, 0)
        XCTAssertEqual(harness.controller.clicked?.element, "e7")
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
    var typed: (tab: TabID, selector: String?, element: String?, text: String, clear: Bool, submit: Bool)?
    var clicked: (tab: TabID, selector: String?, element: String?)?
    var focused: TabID?
    var verifyCalls: [(tab: TabID, expectedURLContains: String?, expectedTitleContains: String?)] = []
    var verifyError: Error?
    var textMatches: [SnapshotElement] = [
        SnapshotElement(handle: "e1", role: "link", tag: "a", text: "Example", href: "https://example.com")
    ]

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

    func focus(tab: TabID) throws -> SafariTab {
        focused = tab
        return SafariTab(
            id: tab,
            windowIndex: tab.windowIndex,
            tabIndex: tab.tabIndex,
            active: true,
            title: "Example",
            url: "https://example.com"
        )
    }

    func verify(tab: TabID, expectedURLContains: String?, expectedTitleContains: String?) throws -> SafariTab {
        verifyCalls.append((tab, expectedURLContains, expectedTitleContains))
        if let verifyError {
            throw verifyError
        }
        return SafariTab(
            id: tab,
            windowIndex: tab.windowIndex,
            tabIndex: tab.tabIndex,
            active: true,
            title: "Example",
            url: "https://example.com"
        )
    }

    func evaluate(tab: TabID, script: String, asJSON: Bool) throws -> String {
        asJSON ? #"{"value":"ok"}"# : "ok"
    }

    func snapshot(tab: TabID, type: SnapshotType, maxElements: Int, maxText: Int) throws -> PageSnapshot {
        PageSnapshot(
            ok: true,
            tab: tab,
            snapshotID: "s1",
            page: PageInfo(title: "Example", url: "https://example.com", readyState: "complete"),
            items: [SnapshotElement(handle: "e1", role: "link", tag: "a", text: "Example")],
            warnings: [],
            nextActions: ["click --element e1"]
        )
    }

    func extract(tab: TabID, type: ExtractType, maxItems: Int, maxText: Int) throws -> ExtractResult {
        ExtractResult(
            ok: true,
            tab: tab,
            type: type,
            page: PageInfo(title: "Example", url: "https://example.com", readyState: "complete"),
            items: [ExtractItem(handle: "e1", kind: type.rawValue, title: "Example", text: "Example")],
            warnings: [],
            nextActions: []
        )
    }

    func findText(
        tab: TabID,
        text: String,
        match: TextMatchMode,
        maxItems: Int,
        linksOnly: Bool
    ) throws -> TextMatchResult {
        TextMatchResult(
            ok: !textMatches.isEmpty,
            tab: tab,
            query: text,
            match: match,
            items: textMatches,
            warnings: [],
            nextActions: textMatches.map { "click --element \($0.handle)" }
        )
    }

    func text(tab: TabID?, selector: String?, element: String?) throws -> ElementText {
        ElementText(selector: selector, element: element, text: "text")
    }

    func html(tab: TabID?, selector: String?, element: String?) throws -> ElementHTML {
        ElementHTML(selector: selector, element: element, html: "<html></html>")
    }

    func click(tab: TabID, selector: String?, element: String?, confirmDestructive: Bool) throws -> ActionResult {
        clicked = (tab, selector, element)
        return ActionResult(action: "click", tab: tab, success: true, detail: selector ?? element)
    }

    func type(
        tab: TabID,
        selector: String?,
        element: String?,
        text: String,
        clear: Bool,
        submit: Bool
    ) throws -> ActionResult {
        typed = (tab, selector, element, text, clear, submit)
        return ActionResult(action: "type", tab: tab, success: true, detail: selector ?? element)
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
