import Foundation

public protocol SafariControlling {
    func status() throws -> SafariStatus
    func listTabs() throws -> [SafariTab]
    func activeTab() throws -> SafariTab
    func open(url: String, disposition: OpenDisposition, activate: Bool) throws -> SafariTab?
    func evaluate(tab: TabID, script: String, asJSON: Bool) throws -> String
    func text(tab: TabID?, selector: String?) throws -> ElementText
    func html(tab: TabID?, selector: String?) throws -> ElementHTML
    func click(tab: TabID, selector: String) throws -> ActionResult
    func type(tab: TabID, selector: String, text: String, clear: Bool, submit: Bool) throws -> ActionResult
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
        return tabs.first(where: \.active) ?? tabs.first
    }

    public func evaluate(tab: TabID, script: String, asJSON: Bool) throws -> String {
        try runJavaScript(tab: tab, source: JavaScriptBuilder.eval(script, wrapAsJSON: asJSON))
    }

    public func text(tab: TabID?, selector: String?) throws -> ElementText {
        let target = try tab ?? activeTab().id
        let response = try decodeDOMResponse(
            runJavaScript(tab: target, source: JavaScriptBuilder.text(selector: selector))
        )
        guard response.ok, let text = response.text else {
            throw SafariError.selectorNotFound(selector ?? "document body")
        }
        return ElementText(selector: selector, text: text)
    }

    public func html(tab: TabID?, selector: String?) throws -> ElementHTML {
        let target = try tab ?? activeTab().id
        let response = try decodeDOMResponse(
            runJavaScript(tab: target, source: JavaScriptBuilder.html(selector: selector))
        )
        guard response.ok, let html = response.html else {
            throw SafariError.selectorNotFound(selector ?? "document documentElement")
        }
        return ElementHTML(selector: selector, html: html)
    }

    public func click(tab: TabID, selector: String) throws -> ActionResult {
        let response = try decodeDOMResponse(
            runJavaScript(tab: tab, source: JavaScriptBuilder.click(selector: selector))
        )
        guard response.ok else {
            throw SafariError.selectorNotFound(selector)
        }
        return ActionResult(action: "click", tab: tab, success: true, detail: selector)
    }

    public func type(
        tab: TabID,
        selector: String,
        text: String,
        clear: Bool,
        submit: Bool
    ) throws -> ActionResult {
        let response = try decodeDOMResponse(
            runJavaScript(
                tab: tab,
                source: JavaScriptBuilder.type(selector: selector, text: text, clear: clear, submit: submit)
            )
        )
        guard response.ok else {
            throw SafariError.selectorNotFound(selector)
        }
        return ActionResult(action: "type", tab: tab, success: true, detail: selector)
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
        return ActionResult(action: "key", tab: tab, success: true, detail: chord.key)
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
        return ActionResult(action: action.rawValue, tab: tab, success: true, detail: nil)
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
    var text: String?
    var html: String?
    var error: String?
}

private struct WaitCheckResponse: Decodable {
    var ok: Bool
}
