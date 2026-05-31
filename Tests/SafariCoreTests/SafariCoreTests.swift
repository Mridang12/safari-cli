import XCTest
@testable import SafariCore

final class SafariCoreTests: XCTestCase {
    func testTabIDParsesWindowAndTabIndexes() throws {
        let id = try TabID.parse("w2t5")

        XCTAssertEqual(id.windowIndex, 2)
        XCTAssertEqual(id.tabIndex, 5)
        XCTAssertEqual(id.rawValue, "w2t5")
    }

    func testTabIDRejectsInvalidValues() {
        XCTAssertThrowsError(try TabID.parse("2:5")) { error in
            XCTAssertEqual(error as? SafariError, .invalidTabIdentifier("2:5"))
        }
    }

    func testKeyChordParsesModifiers() throws {
        let chord = try KeyChord.parse("cmd+shift+l")

        XCTAssertEqual(chord.key, "l")
        XCTAssertEqual(chord.modifiers, [.command, .shift])
    }

    func testJavaScriptBuilderEscapesSelectorLiterals() {
        let script = JavaScriptBuilder.click(selector: #"button[data-label="Go"]"#, element: nil)

        XCTAssertTrue(script.contains(#"button[data-label=\"Go\"]"#))
        XCTAssertTrue(script.contains("document.querySelector"))
    }

    func testListTabsDecodesRunnerResponse() throws {
        let runner = MockRunner(responses: [
            #"[{"id":"w1t1","windowIndex":1,"tabIndex":1,"active":true,"title":"Example","url":"https://example.com"}]"#
        ])
        let controller = SafariController(runner: runner)

        let tabs = try controller.listTabs()

        XCTAssertEqual(tabs.count, 1)
        XCTAssertEqual(tabs[0].id, TabID(windowIndex: 1, tabIndex: 1))
        XCTAssertEqual(tabs[0].title, "Example")
    }

    func testClickUsesTargetTabAndSelector() throws {
        let runner = MockRunner(responses: [
            "{\"ok\":true,\"selector\":\"#go\"}"
        ])
        let controller = SafariController(runner: runner)

        let result = try controller.click(tab: TabID(windowIndex: 1, tabIndex: 2), selector: "#go", element: nil)

        XCTAssertEqual(result.action, "click")
        XCTAssertEqual(runner.calls.count, 1)
        XCTAssertEqual(runner.calls[0].arguments[0], "1")
        XCTAssertEqual(runner.calls[0].arguments[1], "2")
        XCTAssertTrue(runner.calls[0].arguments[2].contains("#go"))
    }

    func testTextThrowsForMissingSelector() {
        let runner = MockRunner(responses: [
            "{\"ok\":false,\"selector\":\"#missing\",\"error\":\"selector not found\"}"
        ])
        let controller = SafariController(runner: runner)

        XCTAssertThrowsError(
            try controller.text(tab: TabID(windowIndex: 1, tabIndex: 1), selector: "#missing", element: nil)
        ) { error in
            XCTAssertEqual(error as? SafariError, .selectorNotFound("#missing"))
        }
    }

    func testWaitReturnsWhenConditionMatches() throws {
        let runner = MockRunner(responses: [
            #"{"ok":true}"#
        ])
        let controller = SafariController(runner: runner)

        let result = try controller.wait(
            tab: TabID(windowIndex: 1, tabIndex: 1),
            condition: .selector("#ready"),
            timeout: 0
        )

        XCTAssertTrue(result.matched)
        XCTAssertEqual(result.condition, "selector #ready")
    }

    func testEvaluateThrowsStructuredJavaScriptErrors() {
        let runner = MockRunner(responses: [
            #"{"ok":false,"error":"javascript_error","message":"boom"}"#
        ])
        let controller = SafariController(runner: runner)

        XCTAssertThrowsError(
            try controller.evaluate(tab: TabID(windowIndex: 1, tabIndex: 1), script: "throw new Error('boom')", asJSON: true)
        ) { error in
            XCTAssertEqual(error as? SafariError, .scriptFailed("boom"))
        }
    }

    func testSnapshotDecodesAgentElements() throws {
        let runner = MockRunner(responses: [
            #"{"ok":true,"tab":"w1t1","snapshotID":"s1","page":{"title":"Example","url":"https://example.com","readyState":"complete","textSignature":"1"},"items":[{"handle":"e1","role":"link","tag":"a","text":"Example","href":"https://example.com","disabled":false,"nextActions":["click --element e1"]}],"warnings":[],"nextActions":["click --element <handle>"]}"#
        ])
        let controller = SafariController(runner: runner)

        let snapshot = try controller.snapshot(
            tab: TabID(windowIndex: 1, tabIndex: 1),
            type: .links,
            maxElements: 10,
            maxText: 80
        )

        XCTAssertEqual(snapshot.snapshotID, "s1")
        XCTAssertEqual(snapshot.items.first?.handle, "e1")
        XCTAssertEqual(snapshot.items.first?.role, "link")
    }
}

private final class MockRunner: SafariScriptRunning, @unchecked Sendable {
    struct Call {
        var source: String
        var arguments: [String]
    }

    var responses: [String]
    private(set) var calls: [Call] = []

    init(responses: [String]) {
        self.responses = responses
    }

    func run(_ source: String, arguments: [String]) throws -> String {
        calls.append(Call(source: source, arguments: arguments))
        guard !responses.isEmpty else {
            throw SafariError.scriptFailed("No mock response.")
        }
        return responses.removeFirst()
    }
}
