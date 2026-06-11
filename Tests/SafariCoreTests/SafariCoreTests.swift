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
        let script = JavaScriptBuilder.click(selector: #"button[data-label="Go"]"#, element: nil, confirmDestructive: false)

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
            ##"{"ok":true,"selector":"#go","observation":{"cartCountText":"1 item"}}"##,
            #"[{"id":"w1t2","windowIndex":1,"tabIndex":2,"active":true,"title":"Example","url":"https://example.com"}]"#,
        ])
        let controller = SafariController(runner: runner)

        let result = try controller.click(tab: TabID(windowIndex: 1, tabIndex: 2), selector: "#go", element: nil)

        XCTAssertEqual(result.action, "click")
        XCTAssertEqual(result.currentTab?.id, TabID(windowIndex: 1, tabIndex: 2))
        XCTAssertEqual(result.observation?.cartCountText, "1 item")
        XCTAssertEqual(runner.calls.count, 2)
        XCTAssertEqual(runner.calls[0].arguments[0], "1")
        XCTAssertEqual(runner.calls[0].arguments[1], "2")
        XCTAssertTrue(runner.calls[0].arguments[2].contains("#go"))
    }

    func testOpenReturnsTabMatchingRequestedHost() throws {
        let runner = MockRunner(responses: [
            "ok",
            #"[{"id":"w1t1","windowIndex":1,"tabIndex":1,"active":true,"title":"Other","url":"https://example.com"},{"id":"w2t1","windowIndex":2,"tabIndex":1,"active":false,"title":"DoorDash","url":"https://www.doordash.com/home"}]"#,
        ])
        let controller = SafariController(runner: runner)

        let tab = try controller.open(url: "https://www.doordash.com", disposition: .window, activate: true)

        XCTAssertEqual(tab?.id, TabID(windowIndex: 2, tabIndex: 1))
        XCTAssertEqual(runner.calls.count, 2)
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
            #"{"ok":true,"tab":"w1t1","snapshotID":"s1","page":{"title":"Example","url":"https://example.com","readyState":"complete","textSignature":"1"},"totalCandidateCount":12,"omittedCount":3,"responseBudgetChars":8000,"items":[{"handle":"e1","role":"link","tag":"a","text":"Example","href":"https://example.com","disabled":false,"nextActions":["click --element e1"]}],"warnings":["response budget reached"],"nextActions":["click --element <handle>"]}"#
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
        XCTAssertEqual(snapshot.totalCandidateCount, 12)
        XCTAssertEqual(snapshot.omittedCount, 3)
        XCTAssertEqual(snapshot.responseBudgetChars, 8000)
        XCTAssertEqual(snapshot.warnings, ["response budget reached"])
    }

    func testExtractCustomizationsScrollCollects() throws {
        let runner = MockRunner(responses: [
            // reset
            #"{"ok":true,"scrollTop":0,"scrollHeight":1000,"clientHeight":400,"atBottom":false}"#,
            // read (atBottom true -> loop stops after one read)
            #"{"ok":true,"scrollTop":0,"scrollHeight":1000,"clientHeight":400,"atBottom":true}"#,
            // finish
            #"{"ok":true,"page":{"title":"Example","url":"https://example.com","readyState":"complete"},"items":[{"kind":"choice_group","title":"Milk Options","text":"Milk Options","group":"Milk Options","optional":false,"required":true,"selectionLimit":"Required • Select 1","selected":["2% Milk"],"selectionState":"selected: 2% Milk","optionCount":2,"options":[{"handle":"e1","label":"2% Milk","inputType":"radio","checked":true,"state":"selected"},{"handle":"e2","label":"Oatmilk","inputType":"radio","checked":false,"state":"not_selected"}],"nextActions":["click --element e1 (currently selected)"]}]}"#
        ])
        let controller = SafariController(runner: runner)

        let result = try controller.extract(
            tab: TabID(windowIndex: 1, tabIndex: 1),
            type: .customizations,
            maxItems: 10,
            maxText: 80
        )

        let group = result.items.first
        XCTAssertEqual(group?.kind, "choice_group")
        XCTAssertEqual(group?.group, "Milk Options")
        XCTAssertEqual(group?.optional, false)
        XCTAssertEqual(group?.selected, ["2% Milk"])
        XCTAssertEqual(group?.selectionState, "selected: 2% Milk")
        XCTAssertEqual(group?.optionCount, 2)
        XCTAssertEqual(group?.options?.first?.state, "selected")
        XCTAssertEqual(group?.options?.last?.state, "not_selected")
        XCTAssertGreaterThanOrEqual(runner.calls.count, 3)
    }

    func testCustomizationsScriptGuaranteesGroupsAndState() {
        let source = JavaScriptBuilder.extract(tab: TabID(windowIndex: 1, tabIndex: 1), type: .customizations, maxItems: 50, maxText: 160)

        XCTAssertTrue(source.contains("budgetChoiceGroups"))
        XCTAssertTrue(source.contains("none selected (optional add-on"))
        XCTAssertTrue(source.contains("state: item.checked === true ? \"selected\""))
    }

    func testModalWaitIgnoresCartDrawer() {
        let source = JavaScriptBuilder.waitCheck(.modalClosed)

        XCTAssertTrue(source.contains("modalClosed: true"))
    }

    func testActionResultDecodesObservation() throws {
        let runner = MockRunner(responses: [
            #"{"ok":true,"element":"e1","observation":{"title":"Example","url":"https://example.com","cartCountText":"1 item","topDialogTitle":"Cart"}}"#,
            #"[{"id":"w1t1","windowIndex":1,"tabIndex":1,"active":true,"title":"Example","url":"https://example.com"}]"#,
        ])
        let controller = SafariController(runner: runner)

        let result = try controller.click(tab: TabID(windowIndex: 1, tabIndex: 1), selector: nil, element: "e1")

        XCTAssertEqual(result.observation?.cartCountText, "1 item")
        XCTAssertEqual(result.observation?.topDialogTitle, "Cart")
    }

    func testSnapshotScriptUsesCompactBudgetedOutput() {
        let source = JavaScriptBuilder.snapshot(
            tab: TabID(windowIndex: 1, tabIndex: 1),
            type: .interactive,
            maxElements: 120,
            maxText: 160
        )

        XCTAssertTrue(source.contains("DEFAULT_RESPONSE_BUDGET_CHARS = 24000"))
        XCTAssertTrue(source.contains("budgetItems(allItems"))
        XCTAssertTrue(source.contains("response budget reached"))
        XCTAssertTrue(source.contains("if (options.includeDebug)"))
        XCTAssertFalse(source.contains("rect: rectFor(el),"))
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
