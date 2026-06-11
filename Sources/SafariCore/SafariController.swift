import Foundation

public protocol SafariControlling {
    func status() throws -> SafariStatus
    func listTabs() throws -> [SafariTab]
    func activeTab() throws -> SafariTab
    func open(url: String, disposition: OpenDisposition, activate: Bool) throws -> SafariTab?
    func focus(tab: TabID) throws -> SafariTab
    func verify(tab: TabID, expectedURLContains: String?, expectedTitleContains: String?) throws -> SafariTab
    func evaluate(tab: TabID, script: String, asJSON: Bool) throws -> String
    func snapshot(tab: TabID, type: SnapshotType, maxElements: Int, maxText: Int) throws -> PageSnapshot
    func extract(tab: TabID, type: ExtractType, maxItems: Int, maxText: Int) throws -> ExtractResult
    func findText(tab: TabID, text: String, match: TextMatchMode, maxItems: Int, linksOnly: Bool) throws -> TextMatchResult
    func text(tab: TabID?, selector: String?, element: String?) throws -> ElementText
    func html(tab: TabID?, selector: String?, element: String?) throws -> ElementHTML
    func click(tab: TabID, selector: String?, element: String?, confirmDestructive: Bool) throws -> ActionResult
    func type(tab: TabID, selector: String?, element: String?, text: String, clear: Bool, submit: Bool) throws -> ActionResult
    func wait(tab: TabID?, condition: WaitCondition, timeout: TimeInterval) throws -> WaitResult
    func key(tab: TabID, chord: KeyChord) throws -> ActionResult
    func navigate(tab: TabID, action: NavigationAction) throws -> ActionResult
    func closeTab(tab: TabID) throws -> ActionResult
    func screenshot(tab: TabID?, windowIndex: Int?, outputPath: String) throws -> ScreenshotResult
}

public final class SafariController: SafariControlling {
    private let runner: SafariScriptRunning
    private let decoder = JSONDecoder()

    public init(runner: SafariScriptRunning = AppleScriptRunner()) {
        self.runner = runner
    }

    public func status() throws -> SafariStatus {
        try decode(SafariStatus.self, from: runner.run(SafariScripts.status, arguments: []))
    }

    public func listTabs() throws -> [SafariTab] {
        try decode([SafariTab].self, from: runner.run(SafariScripts.listTabs, arguments: []))
    }

    public func activeTab() throws -> SafariTab {
        guard let tab = try listTabs().first(where: \.active) else {
            throw SafariError.noActiveTab
        }
        return tab
    }

    public func open(url: String, disposition: OpenDisposition, activate: Bool) throws -> SafariTab? {
        _ = try runner.run(
            SafariScripts.openURL,
            arguments: [url, disposition.rawValue, activate ? "true" : "false"]
        )
        let tabs = try listTabs()
        if let expectedHost = host(from: url) {
            return tabs.first(where: { $0.active && host(from: $0.url) == expectedHost })
                ?? tabs.first(where: { host(from: $0.url) == expectedHost })
                ?? tabs.first(where: \.active)
                ?? tabs.first
        }
        return tabs.first(where: \.active) ?? tabs.first
    }

    public func focus(tab: TabID) throws -> SafariTab {
        _ = try runner.run(
            SafariScripts.activateTab,
            arguments: [String(tab.windowIndex), String(tab.tabIndex)]
        )
        return try tabInfo(tab)
    }

    public func verify(
        tab: TabID,
        expectedURLContains: String? = nil,
        expectedTitleContains: String? = nil
    ) throws -> SafariTab {
        let current = try tabInfo(tab)
        if let expectedURLContains, !expectedURLContains.isEmpty, !current.url.localizedCaseInsensitiveContains(expectedURLContains) {
            throw SafariError.tabMismatch(
                "Tab \(tab) URL mismatch. Expected URL containing '\(expectedURLContains)', found '\(current.url)' titled '\(current.title)'."
            )
        }
        if let expectedTitleContains, !expectedTitleContains.isEmpty, !current.title.localizedCaseInsensitiveContains(expectedTitleContains) {
            throw SafariError.tabMismatch(
                "Tab \(tab) title mismatch. Expected title containing '\(expectedTitleContains)', found '\(current.title)' at '\(current.url)'."
            )
        }
        return current
    }

    public func evaluate(tab: TabID, script: String, asJSON: Bool) throws -> String {
        let result = try runJavaScript(tab: tab, source: JavaScriptBuilder.eval(script, wrapAsJSON: asJSON))
        if let failure = try? decoder.decode(JavaScriptFailure.self, from: Data(result.utf8)), failure.ok == false {
            throw SafariError.scriptFailed(failure.message ?? failure.error ?? "JavaScript evaluation failed.")
        }
        return result
    }

    public func snapshot(tab: TabID, type: SnapshotType, maxElements: Int, maxText: Int) throws -> PageSnapshot {
        try decode(
            PageSnapshot.self,
            from: runJavaScript(
                tab: tab,
                source: JavaScriptBuilder.snapshot(
                    tab: tab,
                    type: type,
                    maxElements: maxElements,
                    maxText: maxText
                )
            )
        )
    }

    public func extract(tab: TabID, type: ExtractType, maxItems: Int, maxText: Int) throws -> ExtractResult {
        if type == .customizations {
            return try collectCustomizations(tab: tab, maxText: maxText)
        }
        return try decode(
            ExtractResult.self,
            from: runJavaScript(
                tab: tab,
                source: JavaScriptBuilder.extract(
                    tab: tab,
                    type: type,
                    maxItems: maxItems,
                    maxText: maxText
                )
            )
        )
    }

    private func collectCustomizations(tab: TabID, maxText: Int) throws -> ExtractResult {
        // Scroll-collect across virtualized/lazy-rendered modals so every choice group
        // and option is captured in a single result, even when off-screen.
        _ = try? runJavaScript(tab: tab, source: JavaScriptBuilder.customizationsScan(mode: "reset", maxText: maxText, step: 0))

        var atBottom = false
        for _ in 0..<20 {
            let readJSON = try runJavaScript(tab: tab, source: JavaScriptBuilder.customizationsScan(mode: "read", maxText: maxText, step: 0))
            let read = try? decoder.decode(ScrollScanRead.self, from: Data(readJSON.utf8))
            if read?.atBottom == true {
                atBottom = true
                break
            }
            Thread.sleep(forTimeInterval: 0.18)
        }
        _ = atBottom

        let finishJSON = try runJavaScript(tab: tab, source: JavaScriptBuilder.customizationsScan(mode: "finish", maxText: maxText, step: 0))
        let finish = try decode(ScrollScanFinish.self, from: finishJSON)
        let warnings = finish.items.isEmpty ? ["no customization groups found in the current modal/page"] : []
        return ExtractResult(
            ok: true,
            tab: tab,
            type: .customizations,
            page: finish.page ?? PageInfo(title: "", url: "", readyState: ""),
            omittedCount: 0,
            responseBudgetChars: nil,
            items: finish.items,
            warnings: warnings,
            nextActions: ["click --element <handle>", "extract --type cart", "snapshot --type interactive"]
        )
    }

    public func findText(
        tab: TabID,
        text: String,
        match: TextMatchMode,
        maxItems: Int,
        linksOnly: Bool
    ) throws -> TextMatchResult {
        try decode(
            TextMatchResult.self,
            from: runJavaScript(
                tab: tab,
                source: JavaScriptBuilder.findText(
                    tab: tab,
                    text: text,
                    match: match,
                    maxItems: maxItems,
                    linksOnly: linksOnly
                )
            )
        )
    }

    public func text(tab: TabID?, selector: String?, element: String?) throws -> ElementText {
        let target = try tab ?? activeTab().id
        let response = try decodeDOMResponse(
            runJavaScript(tab: target, source: JavaScriptBuilder.text(selector: selector, element: element))
        )
        guard response.ok, let text = response.text else {
            try throwDOMFailure(response, selector: selector, element: element)
            throw SafariError.selectorNotFound(selector ?? "document body")
        }
        return ElementText(selector: selector, element: element, text: text)
    }

    public func html(tab: TabID?, selector: String?, element: String?) throws -> ElementHTML {
        let target = try tab ?? activeTab().id
        let response = try decodeDOMResponse(
            runJavaScript(tab: target, source: JavaScriptBuilder.html(selector: selector, element: element))
        )
        guard response.ok, let html = response.html else {
            try throwDOMFailure(response, selector: selector, element: element)
            throw SafariError.selectorNotFound(selector ?? "document documentElement")
        }
        return ElementHTML(selector: selector, element: element, html: html)
    }

    public func click(tab: TabID, selector: String?, element: String?, confirmDestructive: Bool = false) throws -> ActionResult {
        let response = try decodeDOMResponse(
            runJavaScript(
                tab: tab,
                source: JavaScriptBuilder.click(
                    selector: selector,
                    element: element,
                    confirmDestructive: confirmDestructive
                )
            )
        )
        guard response.ok else {
            try throwDOMFailure(response, selector: selector, element: element)
            throw SafariError.selectorNotFound(selector ?? element ?? "target")
        }
        return ActionResult(
            action: "click",
            tab: tab,
            success: true,
            detail: selector ?? element,
            currentTab: try? tabInfo(tab),
            observation: response.observation
        )
    }

    public func type(
        tab: TabID,
        selector: String?,
        element: String?,
        text: String,
        clear: Bool,
        submit: Bool
    ) throws -> ActionResult {
        let response = try decodeDOMResponse(
            runJavaScript(
                tab: tab,
                source: JavaScriptBuilder.type(
                    selector: selector,
                    element: element,
                    text: text,
                    clear: clear,
                    submit: submit
                )
            )
        )
        guard response.ok else {
            try throwDOMFailure(response, selector: selector, element: element)
            throw SafariError.selectorNotFound(selector ?? element ?? "target")
        }
        return ActionResult(
            action: "type",
            tab: tab,
            success: true,
            detail: selector ?? element,
            currentTab: try? tabInfo(tab),
            observation: response.observation
        )
    }

    public func wait(tab: TabID?, condition: WaitCondition, timeout: TimeInterval) throws -> WaitResult {
        let target = try tab ?? activeTab().id
        let startedAt = Date()
        let deadline = startedAt.addingTimeInterval(max(timeout, 0))

        repeat {
            let response = try decodeWaitResponse(
                runJavaScript(tab: target, source: JavaScriptBuilder.waitCheck(condition))
            )
            if response.ok {
                return WaitResult(
                    condition: condition.label,
                    matched: true,
                    elapsedSeconds: Date().timeIntervalSince(startedAt)
                )
            }

            Thread.sleep(forTimeInterval: 0.2)
        } while Date() <= deadline

        throw SafariError.timeout("Timed out waiting for \(condition.label).")
    }

    public func key(tab: TabID, chord: KeyChord) throws -> ActionResult {
        _ = try runner.run(
            SafariScripts.keyStroke(chord),
            arguments: [String(tab.windowIndex), String(tab.tabIndex)]
        )
        return ActionResult(action: "key", tab: tab, success: true, detail: chord.key, currentTab: try? tabInfo(tab))
    }

    public func navigate(tab: TabID, action: NavigationAction) throws -> ActionResult {
        let source: String
        switch action {
        case .reload:
            source = #"(() => { window.location.reload(); return "ok"; })()"#
        case .back:
            source = #"(() => { window.history.back(); return "ok"; })()"#
        case .forward:
            source = #"(() => { window.history.forward(); return "ok"; })()"#
        }

        _ = try runJavaScript(tab: tab, source: source)
        return ActionResult(action: action.rawValue, tab: tab, success: true, detail: nil, currentTab: try? tabInfo(tab))
    }

    public func closeTab(tab: TabID) throws -> ActionResult {
        _ = try runner.run(
            SafariScripts.closeTab,
            arguments: [String(tab.windowIndex), String(tab.tabIndex)]
        )
        return ActionResult(action: "close-tab", tab: tab, success: true, detail: nil)
    }

    public func screenshot(tab: TabID?, windowIndex: Int?, outputPath: String) throws -> ScreenshotResult {
        let targetWindow: Int
        if let tab {
            _ = try runner.run(
                SafariScripts.activateTab,
                arguments: [String(tab.windowIndex), String(tab.tabIndex)]
            )
            targetWindow = 1
        } else if let windowIndex {
            _ = try runner.run(
                SafariScripts.activateWindow,
                arguments: [String(windowIndex)]
            )
            targetWindow = 1
        } else {
            targetWindow = try activeTab().windowIndex
        }

        let bounds = try parseBounds(
            runner.run(SafariScripts.windowBounds, arguments: [String(targetWindow)])
        )
        try capture(bounds: bounds, outputPath: outputPath)
        return ScreenshotResult(output: outputPath, windowIndex: targetWindow)
    }

    private func runJavaScript(tab: TabID, source: String) throws -> String {
        try runner.run(
            SafariScripts.doJavaScript,
            arguments: [String(tab.windowIndex), String(tab.tabIndex), source]
        )
    }

    private func tabInfo(_ tab: TabID) throws -> SafariTab {
        let tabs = try listTabs()
        guard let current = tabs.first(where: { $0.id == tab }) else {
            throw SafariError.staleTab("Tab \(tab) no longer exists. Run `safari-cli tabs --json` and choose the current tab id.")
        }
        return current
    }

    private func host(from url: String) -> String? {
        guard let host = URL(string: url)?.host?.lowercased() else {
            return nil
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private func decode<T: Decodable>(_ type: T.Type, from json: String) throws -> T {
        do {
            return try decoder.decode(type, from: Data(json.utf8))
        } catch {
            throw SafariError.scriptFailed("Failed to parse Safari response: \(error.localizedDescription)")
        }
    }

    private func decodeDOMResponse(_ json: String) throws -> DOMResponse {
        try decode(DOMResponse.self, from: json)
    }

    private func decodeWaitResponse(_ json: String) throws -> WaitCheckResponse {
        try decode(WaitCheckResponse.self, from: json)
    }

    private func throwDOMFailure(_ response: DOMResponse, selector: String?, element: String?) throws {
        switch response.error {
        case "element_not_found":
            throw SafariError.elementNotFound(element ?? "")
        case "selector_not_found", "selector not found":
            throw SafariError.selectorNotFound(selector ?? "")
        case "ambiguous_match":
            throw SafariError.ambiguousMatch(response.message ?? "Target matched multiple elements.")
        case .some(let error):
            throw SafariError.scriptFailed(response.message ?? error)
        case .none:
            return
        }
    }

    private func parseBounds(_ rawValue: String) throws -> (x: Int, y: Int, width: Int, height: Int) {
        let parts = rawValue.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 4 else {
            throw SafariError.screenshotFailed("Unexpected Safari window bounds '\(rawValue)'.")
        }

        return (
            x: parts[0],
            y: parts[1],
            width: max(parts[2] - parts[0], 1),
            height: max(parts[3] - parts[1], 1)
        )
    }

    private func capture(bounds: (x: Int, y: Int, width: Int, height: Int), outputPath: String) throws {
        #if os(macOS)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = [
            "-x",
            "-o",
            "-R",
            "\(bounds.x),\(bounds.y),\(bounds.width),\(bounds.height)",
            outputPath,
        ]

        do {
            try process.run()
        } catch {
            throw SafariError.screenshotFailed("Failed to launch screencapture: \(error.localizedDescription)")
        }

        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw SafariError.screenshotFailed("screencapture exited with status \(process.terminationStatus).")
        }
        #else
        throw SafariError.unsupportedPlatform
        #endif
    }
}

private struct DOMResponse: Decodable {
    var ok: Bool
    var selector: String?
    var element: String?
    var text: String?
    var html: String?
    var error: String?
    var message: String?
    var actionRole: String?
    var observation: PageObservation?
}

private struct WaitCheckResponse: Decodable {
    var ok: Bool
}

private struct ScrollScanRead: Decodable {
    var ok: Bool
    var atBottom: Bool?
}

private struct ScrollScanFinish: Decodable {
    var ok: Bool
    var page: PageInfo?
    var items: [ExtractItem]
}

private struct JavaScriptFailure: Decodable {
    var ok: Bool?
    var error: String?
    var message: String?
}
