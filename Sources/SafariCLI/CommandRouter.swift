import Foundation
import SafariCore

public final class CommandRouter {
    public typealias Output = (String) -> Void

    private let controller: SafariControlling
    private let stdout: Output
    private let stderr: Output

    public convenience init(controller: SafariControlling = SafariController()) {
        self.init(
            controller: controller,
            stdout: { print($0) },
            stderr: { message in
                FileHandle.standardError.write(Data((message + "\n").utf8))
            }
        )
    }

    public init(controller: SafariControlling, stdout: @escaping Output, stderr: @escaping Output) {
        self.controller = controller
        self.stdout = stdout
        self.stderr = stderr
    }

    @discardableResult
    public func run(_ arguments: [String]) -> Int {
        if arguments.isEmpty || arguments == ["--help"] || arguments == ["-h"] {
            stdout(Self.helpText)
            return 0
        }

        let wantsJSON = arguments.contains("--json")
        let pretty = arguments.contains("--pretty")

        do {
            let parsed = try ParsedArguments.parse(arguments)
            if parsed.command == "help" || parsed.flag("help") {
                stdout(Self.helpText)
                return 0
            }
            return try run(parsed)
        } catch {
            return fail(error, json: wantsJSON, pretty: pretty)
        }
    }

    private func run(_ parsed: ParsedArguments) throws -> Int {
        let json = parsed.flag("json")
        let pretty = parsed.flag("pretty")

        switch parsed.command {
        case "status":
            let status = try controller.status()
            emit(status, json: json, pretty: pretty) {
                """
                Safari installed: \(status.installed ? "yes" : "no")
                Safari running: \(status.running ? "yes" : "no")
                Automation: \(status.automation)
                JavaScript from Apple Events: \(status.javascriptFromAppleEvents)
                """
            }

        case "open":
            let url = try requiredValue("url", in: parsed)
            let disposition = try openDisposition(from: parsed)
            let tab = try controller.open(url: url, disposition: disposition, activate: parsed.flag("activate"))
            emit(OptionalTabOutput(tab: tab), json: json, pretty: pretty) {
                if let tab {
                    return "\(tab.id) \(tab.title)\n\(tab.url)"
                }
                return "opened"
            }

        case "tabs":
            let tabs = try controller.listTabs()
            emit(tabs, json: json, pretty: pretty) {
                tabs.map { tab in
                    let marker = tab.active ? "*" : " "
                    return "\(marker) \(tab.id) \(tab.title) \(tab.url)"
                }.joined(separator: "\n")
            }

        case "active":
            let tab = try controller.activeTab()
            emit(tab, json: json, pretty: pretty) {
                "\(tab.id) \(tab.title)\n\(tab.url)"
            }

        case "focus":
            let tab = try requiredTab(in: parsed)
            let focused = try controller.focus(tab: tab)
            try verifyTabIfNeeded(focused.id, in: parsed)
            emit(focused, json: json, pretty: pretty) {
                "\(focused.id) \(focused.title)\n\(focused.url)"
            }

        case "eval":
            let tab = try guardedRequiredTab(in: parsed)
            let script = try requiredValue("js", in: parsed)
            stdout(try controller.evaluate(tab: tab, script: script, asJSON: json))

        case "snapshot":
            let tab = try guardedRequiredTab(in: parsed)
            let type = try snapshotType(from: parsed.value("type"))
            let maxElements = try intValue("max-elements", in: parsed, default: 120)
            let maxText = try intValue("max-text", in: parsed, default: 120)
            let snapshot = try controller.snapshot(
                tab: tab,
                type: type,
                maxElements: maxElements,
                maxText: maxText
            )
            emit(snapshot, json: true, pretty: pretty) {
                snapshot.items.map { "\($0.handle) [\($0.role)] \($0.text)" }.joined(separator: "\n")
            }

        case "extract":
            let tab = try guardedRequiredTab(in: parsed)
            let type = try extractType(from: requiredValue("type", in: parsed))
            let maxItems = try intValue("max-items", in: parsed, default: 80)
            let maxText = try intValue("max-text", in: parsed, default: 160)
            let result = try controller.extract(tab: tab, type: type, maxItems: maxItems, maxText: maxText)
            emit(result, json: true, pretty: pretty) {
                result.items.map { item in
                    [item.handle, item.kind, item.title, item.price, item.text]
                        .compactMap { $0 }
                        .joined(separator: " | ")
                }.joined(separator: "\n")
            }

        case "find-text":
            let result = try controller.findText(
                tab: guardedRequiredTab(in: parsed),
                text: requiredValue("text", in: parsed),
                match: try matchMode(from: parsed.value("match")),
                maxItems: try intValue("max-items", in: parsed, default: 20),
                linksOnly: parsed.flag("links-only")
            )
            emit(result, json: json, pretty: pretty) {
                result.items.map { "\($0.handle) [\($0.role)] \($0.text)" }.joined(separator: "\n")
            }

        case "click-text":
            return try runTextAction(parsed, linksOnly: false, json: json, pretty: pretty) { tab, element in
                try controller.click(
                    tab: tab,
                    selector: nil,
                    element: element.handle,
                    confirmDestructive: parsed.flag("confirm-destructive")
                )
            }

        case "open-link":
            if let element = parsed.value("element") {
                let result = try controller.click(
                    tab: guardedRequiredTab(in: parsed),
                    selector: nil,
                    element: element,
                    confirmDestructive: parsed.flag("confirm-destructive")
                )
                emit(result, json: json, pretty: pretty) { "\(result.action) ok on \(result.tab)" }
            } else {
                return try runTextAction(parsed, linksOnly: true, json: json, pretty: pretty) { tab, element in
                    try controller.click(
                        tab: tab,
                        selector: nil,
                        element: element.handle,
                        confirmDestructive: parsed.flag("confirm-destructive")
                    )
                }
            }

        case "text":
            let result = try controller.text(
                tab: guardedOptionalTab(in: parsed),
                selector: try optionalTargetSelector(in: parsed),
                element: try optionalTargetElement(in: parsed)
            )
            emit(result, json: json, pretty: pretty) { result.text }

        case "html":
            let result = try controller.html(
                tab: guardedOptionalTab(in: parsed),
                selector: try optionalTargetSelector(in: parsed),
                element: try optionalTargetElement(in: parsed)
            )
            emit(result, json: json, pretty: pretty) { result.html }

        case "click":
            let result = try controller.click(
                tab: guardedRequiredTab(in: parsed),
                selector: try requiredTargetSelectorOrNil(in: parsed),
                element: try requiredTargetElementOrNil(in: parsed),
                confirmDestructive: parsed.flag("confirm-destructive")
            )
            emit(result, json: json, pretty: pretty) { "\(result.action) ok on \(result.tab)" }

        case "type":
            let result = try controller.type(
                tab: guardedRequiredTab(in: parsed),
                selector: try requiredTargetSelectorOrNil(in: parsed),
                element: try requiredTargetElementOrNil(in: parsed),
                text: requiredValue("text", in: parsed),
                clear: parsed.flag("clear"),
                submit: parsed.flag("submit")
            )
            emit(result, json: json, pretty: pretty) { "\(result.action) ok on \(result.tab)" }

        case "key":
            let chord = try KeyChord.parse(requiredValue("keys", in: parsed))
            let result = try controller.key(tab: guardedRequiredTab(in: parsed), chord: chord)
            emit(result, json: json, pretty: pretty) { "\(result.action) ok on \(result.tab)" }

        case "wait":
            let condition = try waitCondition(from: parsed)
            let timeout = try timeout(from: parsed.value("timeout"))
            let result = try controller.wait(tab: guardedOptionalTab(in: parsed), condition: condition, timeout: timeout)
            emit(result, json: json, pretty: pretty) {
                "matched \(result.condition) in \(String(format: "%.2f", result.elapsedSeconds))s"
            }

        case "wait-loaded":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .loaded,
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "loaded in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-text":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .text(requiredValue("text", in: parsed)),
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "text matched in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-results-changed":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .resultsChanged(requiredValue("since-snapshot", in: parsed)),
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "results changed in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-network-idle":
            let idle = try timeout(from: parsed.value("idle") ?? "750ms")
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .networkIdle(idle),
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "network idle in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-dom-changed":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .domChanged(requiredValue("since-signature", in: parsed)),
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "DOM changed in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-modal-open":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .modalOpen,
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "modal opened in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-modal-closed":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .modalClosed,
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "modal closed in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "wait-cart-count-changed":
            let result = try controller.wait(
                tab: guardedRequiredTab(in: parsed),
                condition: .cartCountChanged(requiredValue("from", in: parsed)),
                timeout: try timeout(from: parsed.value("timeout"))
            )
            emit(result, json: json, pretty: pretty) { "cart count changed in \(String(format: "%.2f", result.elapsedSeconds))s" }

        case "screenshot":
            let output = try requiredValue("output", in: parsed)
            if parsed.value("tab") != nil && parsed.value("window") != nil {
                throw SafariError.invalidArgument("Use only one of --tab or --window.")
            }
            let result = try controller.screenshot(
                tab: guardedOptionalTab(in: parsed),
                windowIndex: optionalWindow(in: parsed),
                outputPath: output
            )
            emit(result, json: json, pretty: pretty) { result.output }

        case "reload", "back", "forward":
            guard let action = NavigationAction(rawValue: parsed.command) else {
                throw SafariError.invalidArgument("Unknown navigation command '\(parsed.command)'.")
            }
            let result = try controller.navigate(tab: guardedRequiredTab(in: parsed), action: action)
            emit(result, json: json, pretty: pretty) { "\(result.action) ok on \(result.tab)" }

        case "close-tab":
            let result = try controller.closeTab(tab: guardedRequiredTab(in: parsed))
            emit(result, json: json, pretty: pretty) { "\(result.action) ok on \(result.tab)" }

        default:
            throw SafariError.invalidArgument("Unknown command '\(parsed.command)'. Run `safari-cli --help` for usage.")
        }

        return 0
    }

    private func runTextAction(
        _ parsed: ParsedArguments,
        linksOnly: Bool,
        json: Bool,
        pretty: Bool,
        action: (TabID, SnapshotElement) throws -> ActionResult
    ) throws -> Int {
        let tab = try guardedRequiredTab(in: parsed)
        let result = try controller.findText(
            tab: tab,
            text: requiredValue("text", in: parsed),
            match: try matchMode(from: parsed.value("match")),
            maxItems: try intValue("max-items", in: parsed, default: 20),
            linksOnly: linksOnly
        )
        let selected = try selectedElement(from: result, index: parsed.value("index"))
        let actionResult = try action(tab, selected)
        emit(actionResult, json: json, pretty: pretty) { "\(actionResult.action) ok on \(actionResult.tab)" }
        return 0
    }

    private func selectedElement(from result: TextMatchResult, index rawIndex: String?) throws -> SnapshotElement {
        if let rawIndex {
            guard let index = Int(rawIndex), index > 0, index <= result.items.count else {
                throw SafariError.invalidArgument("--index must be between 1 and \(max(result.items.count, 1)).")
            }
            return result.items[index - 1]
        }

        guard result.items.count == 1, let item = result.items.first else {
            if result.items.isEmpty {
                throw SafariError.elementNotFound(result.query)
            }

            let candidates = result.items.enumerated().map { index, item in
                "\(index + 1). \(item.handle) [\(item.role)] \(item.text)"
            }.joined(separator: "\n")
            throw SafariError.ambiguousMatch(
                "Text matched \(result.items.count) elements. Retry with --index after choosing a candidate:\n\(candidates)"
            )
        }

        return item
    }

    private func requiredValue(_ name: String, in parsed: ParsedArguments) throws -> String {
        guard let value = parsed.value(name), !value.isEmpty else {
            throw SafariError.invalidArgument("Missing required --\(name).")
        }
        return value
    }

    private func requiredTab(in parsed: ParsedArguments) throws -> TabID {
        try TabID.parse(requiredValue("tab", in: parsed))
    }

    private func guardedRequiredTab(in parsed: ParsedArguments) throws -> TabID {
        let tab = try requiredTab(in: parsed)
        try verifyTabIfNeeded(tab, in: parsed)
        return tab
    }

    private func optionalTab(in parsed: ParsedArguments) throws -> TabID? {
        guard let value = parsed.value("tab") else {
            return nil
        }
        return try TabID.parse(value)
    }

    private func guardedOptionalTab(in parsed: ParsedArguments) throws -> TabID? {
        guard let tab = try optionalTab(in: parsed) else {
            return nil
        }
        try verifyTabIfNeeded(tab, in: parsed)
        return tab
    }

    private func verifyTabIfNeeded(_ tab: TabID, in parsed: ParsedArguments) throws {
        let expectedURLContains = parsed.value("expect-url-contains")
        let expectedTitleContains = parsed.value("expect-title-contains")
        if expectedURLContains != nil || expectedTitleContains != nil {
            _ = try controller.verify(
                tab: tab,
                expectedURLContains: expectedURLContains,
                expectedTitleContains: expectedTitleContains
            )
        }
    }

    private func optionalWindow(in parsed: ParsedArguments) throws -> Int? {
        guard let value = parsed.value("window") else {
            return nil
        }
        guard let windowIndex = Int(value), windowIndex > 0 else {
            throw SafariError.invalidArgument("--window must be a positive integer.")
        }
        return windowIndex
    }

    private func optionalTargetSelector(in parsed: ParsedArguments) throws -> String? {
        if parsed.value("selector") != nil && parsed.value("element") != nil {
            throw SafariError.invalidArgument("Use only one of --selector or --element.")
        }
        return parsed.value("selector")
    }

    private func optionalTargetElement(in parsed: ParsedArguments) throws -> String? {
        if parsed.value("selector") != nil && parsed.value("element") != nil {
            throw SafariError.invalidArgument("Use only one of --selector or --element.")
        }
        return parsed.value("element")
    }

    private func requiredTargetSelectorOrNil(in parsed: ParsedArguments) throws -> String? {
        let selector = try optionalTargetSelector(in: parsed)
        let element = try optionalTargetElement(in: parsed)
        if selector == nil && element == nil {
            throw SafariError.invalidArgument("Missing required --selector or --element.")
        }
        return selector
    }

    private func requiredTargetElementOrNil(in parsed: ParsedArguments) throws -> String? {
        let selector = try optionalTargetSelector(in: parsed)
        let element = try optionalTargetElement(in: parsed)
        if selector == nil && element == nil {
            throw SafariError.invalidArgument("Missing required --selector or --element.")
        }
        return element
    }

    private func openDisposition(from parsed: ParsedArguments) throws -> OpenDisposition {
        if parsed.flag("new-tab") && parsed.flag("new-window") {
            throw SafariError.invalidArgument("Use only one of --new-tab or --new-window.")
        }
        if parsed.flag("new-window") {
            return .window
        }
        if parsed.flag("new-tab") {
            return .tab
        }
        return .current
    }

    private func waitCondition(from parsed: ParsedArguments) throws -> WaitCondition {
        let conditions: [WaitCondition?] = [
            parsed.value("selector").map(WaitCondition.selector),
            parsed.value("element").map(WaitCondition.element),
            parsed.value("url-contains").map(WaitCondition.urlContains),
            parsed.value("title-contains").map(WaitCondition.titleContains),
            parsed.value("text").map(WaitCondition.text),
            parsed.flag("loaded") ? .loaded : nil,
            parsed.value("since-snapshot").map(WaitCondition.resultsChanged),
            parsed.value("network-idle").flatMap { try? timeout(from: $0) }.map(WaitCondition.networkIdle),
        ]

        let selected = conditions.compactMap { $0 }
        guard selected.count == 1, let condition = selected.first else {
            throw SafariError.invalidArgument(
                "Specify exactly one wait condition: --selector, --element, --url-contains, --title-contains, --text, --loaded, --since-snapshot, or --network-idle."
            )
        }
        return condition
    }

    private func snapshotType(from rawValue: String?) throws -> SnapshotType {
        let value = rawValue ?? SnapshotType.all.rawValue
        guard let type = SnapshotType(rawValue: value) else {
            throw SafariError.invalidArgument("Invalid snapshot type '\(value)'.")
        }
        return type
    }

    private func extractType(from rawValue: String) throws -> ExtractType {
        guard let type = ExtractType(rawValue: rawValue) else {
            throw SafariError.invalidArgument("Invalid extract type '\(rawValue)'.")
        }
        return type
    }

    private func matchMode(from rawValue: String?) throws -> TextMatchMode {
        let value = rawValue ?? TextMatchMode.exact.rawValue
        guard let mode = TextMatchMode(rawValue: value) else {
            throw SafariError.invalidArgument("Invalid match mode '\(value)'.")
        }
        return mode
    }

    private func intValue(_ name: String, in parsed: ParsedArguments, default defaultValue: Int) throws -> Int {
        guard let rawValue = parsed.value(name) else {
            return defaultValue
        }
        guard let value = Int(rawValue), value > 0 else {
            throw SafariError.invalidArgument("--\(name) must be a positive integer.")
        }
        return value
    }

    private func timeout(from rawValue: String?) throws -> TimeInterval {
        guard let rawValue, !rawValue.isEmpty else {
            return 30
        }

        if rawValue.hasSuffix("ms"), let value = Double(rawValue.dropLast(2)) {
            return value / 1_000
        }
        if rawValue.hasSuffix("s"), let value = Double(rawValue.dropLast()) {
            return value
        }
        if rawValue.hasSuffix("m"), let value = Double(rawValue.dropLast()) {
            return value * 60
        }
        if let value = Double(rawValue) {
            return value
        }

        throw SafariError.invalidArgument("Invalid timeout '\(rawValue)'. Use values like 500ms, 10s, or 1m.")
    }

    private func emit<T: Encodable>(_ value: T, json: Bool, pretty: Bool, text: () -> String) {
        if json {
            do {
                let encoder = makeEncoder(pretty: pretty)
                let data = try encoder.encode(value)
                stdout(String(data: data, encoding: .utf8) ?? "{}")
            } catch {
                stderr("error: failed to encode JSON output: \(error.localizedDescription)")
            }
        } else {
            stdout(text())
        }
    }

    private func fail(_ error: Error, json: Bool, pretty: Bool) -> Int {
        let safariError = error as? SafariError
        let message = safariError?.errorDescription ?? error.localizedDescription
        let output = ErrorOutput(ok: false, error: safariError?.code ?? "error", message: message)

        if json, let data = try? makeEncoder(pretty: pretty).encode(output), let jsonText = String(data: data, encoding: .utf8) {
            stderr(jsonText)
        } else {
            stderr("error: \(message)")
        }

        if case .invalidArgument? = safariError {
            return 64
        }
        if case .invalidTabIdentifier? = safariError {
            return 64
        }
        return 1
    }

    private func makeEncoder(pretty: Bool) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return encoder
    }

    public static let helpText = """
    Usage: safari-cli <command> [options]

    Commands:
      status [--json] [--pretty]
      open --url <url> [--new-tab|--new-window] [--activate] [--json] [--pretty]
      tabs [--json] [--pretty]
      active [--json] [--pretty]
      focus --tab <id> [--expect-url-contains <text>] [--expect-title-contains <text>] [--json] [--pretty]
      eval --tab <id> --js <script> [--json]
      snapshot --tab <id> [--type all|interactive|links|forms|cards|prices|headings] [--max-elements <n>] [--max-text <n>] [--json] [--pretty]
      extract --tab <id> --type links|forms|cards|controls|customizations|cart|prices|tables [--max-items <n>] [--max-text <n>] [--json] [--pretty]
      find-text --tab <id> --text <text> [--match exact|contains|prefix|regex] [--links-only] [--json] [--pretty]
      click-text --tab <id> --text <text> [--match exact|contains|prefix|regex] [--index <n>] [--confirm-destructive] [--json] [--pretty]
      open-link --tab <id> (--text <text>|--element <handle>) [--match exact|contains|prefix|regex] [--index <n>] [--confirm-destructive] [--json] [--pretty]
      text [--tab <id>] [--selector <css>|--element <handle>] [--json] [--pretty]
      html [--tab <id>] [--selector <css>|--element <handle>] [--json] [--pretty]
      click --tab <id> (--selector <css>|--element <handle>) [--confirm-destructive] [--json] [--pretty]
      type --tab <id> (--selector <css>|--element <handle>) --text <text> [--clear] [--submit] [--json] [--pretty]
      key --tab <id> --keys <chord> [--json] [--pretty]
      wait [--tab <id>] (--selector <css>|--element <handle>|--url-contains <text>|--title-contains <text>|--text <text>|--loaded|--since-snapshot <id>|--network-idle <duration>) [--timeout <duration>] [--json] [--pretty]
      wait-loaded --tab <id> [--timeout <duration>] [--json] [--pretty]
      wait-text --tab <id> --text <text> [--timeout <duration>] [--json] [--pretty]
      wait-results-changed --tab <id> --since-snapshot <id> [--timeout <duration>] [--json] [--pretty]
      wait-network-idle --tab <id> [--idle <duration>] [--timeout <duration>] [--json] [--pretty]
      wait-dom-changed --tab <id> --since-signature <text> [--timeout <duration>] [--json] [--pretty]
      wait-modal-open --tab <id> [--timeout <duration>] [--json] [--pretty]
      wait-modal-closed --tab <id> [--timeout <duration>] [--json] [--pretty]
      wait-cart-count-changed --tab <id> --from <text> [--timeout <duration>] [--json] [--pretty]
      screenshot --output <path> [--tab <id>|--window <index>] [--json] [--pretty]
      reload --tab <id> [--json] [--pretty]
      back --tab <id> [--json] [--pretty]
      forward --tab <id> [--json] [--pretty]
      close-tab --tab <id> [--json] [--pretty]

    Tab ids come from `safari-cli tabs` and look like w1t2.
    State-changing commands require --tab.
    Use `snapshot --tab <id> --json` to get handles like e17 for follow-up actions.
    Dense snapshot/extract output is response-budgeted and reports omittedCount when summarized.
    Page commands accept --expect-url-contains and --expect-title-contains to avoid acting on the wrong tab.
    """
}

private struct OptionalTabOutput: Encodable {
    var tab: SafariTab?
}

private struct ErrorOutput: Encodable {
    var ok: Bool
    var error: String
    var message: String
}
