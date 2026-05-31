import Foundation
import SafariCore

public final class CommandRouter {
    public typealias Output = (String) -> Void

    private let controller: SafariControlling
    private let stdout: Output
    private let stderr: Output
    private let encoder: JSONEncoder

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
        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    @discardableResult
    public func run(_ arguments: [String]) -> Int {
        if arguments.isEmpty || arguments == ["--help"] || arguments == ["-h"] {
            stdout(Self.helpText)
            return 0
        }

        let wantsJSON = arguments.contains("--json")

        do {
            let parsed = try ParsedArguments.parse(arguments)
            if parsed.command == "help" || parsed.flag("help") {
                stdout(Self.helpText)
                return 0
            }
            return try run(parsed)
        } catch {
            return fail(error, json: wantsJSON)
        }
    }

    private func run(_ parsed: ParsedArguments) throws -> Int {
        let json = parsed.flag("json")

        switch parsed.command {
        case "status":
            let status = try controller.status()
            emit(status, json: json) {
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
            emit(OptionalTabOutput(tab: tab), json: json) {
                if let tab {
                    return "\(tab.id) \(tab.title)\n\(tab.url)"
                }
                return "opened"
            }

        case "tabs":
            let tabs = try controller.listTabs()
            emit(tabs, json: json) {
                tabs.map { tab in
                    let marker = tab.active ? "*" : " "
                    return "\(marker) \(tab.id) \(tab.title) \(tab.url)"
                }.joined(separator: "\n")
            }

        case "active":
            let tab = try controller.activeTab()
            emit(tab, json: json) {
                "\(tab.id) \(tab.title)\n\(tab.url)"
            }

        case "eval":
            let tab = try requiredTab(in: parsed)
            let script = try requiredValue("js", in: parsed)
            let result = try controller.evaluate(tab: tab, script: script, asJSON: json)
            stdout(result)

        case "text":
            let result = try controller.text(tab: optionalTab(in: parsed), selector: parsed.value("selector"))
            emit(result, json: json) { result.text }

        case "html":
            let result = try controller.html(tab: optionalTab(in: parsed), selector: parsed.value("selector"))
            emit(result, json: json) { result.html }

        case "click":
            let result = try controller.click(
                tab: requiredTab(in: parsed),
                selector: requiredValue("selector", in: parsed)
            )
            emit(result, json: json) { "\(result.action) ok on \(result.tab)" }

        case "type":
            let result = try controller.type(
                tab: requiredTab(in: parsed),
                selector: requiredValue("selector", in: parsed),
                text: requiredValue("text", in: parsed),
                clear: parsed.flag("clear"),
                submit: parsed.flag("submit")
            )
            emit(result, json: json) { "\(result.action) ok on \(result.tab)" }

        case "key":
            let chord = try KeyChord.parse(requiredValue("keys", in: parsed))
            let result = try controller.key(tab: requiredTab(in: parsed), chord: chord)
            emit(result, json: json) { "\(result.action) ok on \(result.tab)" }

        case "wait":
            let condition = try waitCondition(from: parsed)
            let timeout = try timeout(from: parsed.value("timeout"))
            let result = try controller.wait(tab: optionalTab(in: parsed), condition: condition, timeout: timeout)
            emit(result, json: json) {
                "matched \(result.condition) in \(String(format: "%.2f", result.elapsedSeconds))s"
            }

        case "screenshot":
            let output = try requiredValue("output", in: parsed)
            if parsed.value("tab") != nil && parsed.value("window") != nil {
                throw SafariError.invalidArgument("Use only one of --tab or --window.")
            }
            let result = try controller.screenshot(
                tab: optionalTab(in: parsed),
                windowIndex: optionalWindow(in: parsed),
                outputPath: output
            )
            emit(result, json: json) { result.output }

        case "reload", "back", "forward":
            guard let action = NavigationAction(rawValue: parsed.command) else {
                throw SafariError.invalidArgument("Unknown navigation command '\(parsed.command)'.")
            }
            let result = try controller.navigate(tab: requiredTab(in: parsed), action: action)
            emit(result, json: json) { "\(result.action) ok on \(result.tab)" }

        case "close-tab":
            let result = try controller.closeTab(tab: requiredTab(in: parsed))
            emit(result, json: json) { "\(result.action) ok on \(result.tab)" }

        default:
            throw SafariError.invalidArgument("Unknown command '\(parsed.command)'. Run `safari-cli --help` for usage.")
        }

        return 0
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

    private func optionalTab(in parsed: ParsedArguments) throws -> TabID? {
        guard let value = parsed.value("tab") else {
            return nil
        }
        return try TabID.parse(value)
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
            parsed.value("url-contains").map(WaitCondition.urlContains),
            parsed.value("title-contains").map(WaitCondition.titleContains),
        ]

        let selected = conditions.compactMap { $0 }
        guard selected.count == 1, let condition = selected.first else {
            throw SafariError.invalidArgument("Specify exactly one wait condition: --selector, --url-contains, or --title-contains.")
        }
        return condition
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

    private func emit<T: Encodable>(_ value: T, json: Bool, text: () -> String) {
        if json {
            do {
                let data = try encoder.encode(value)
                stdout(String(data: data, encoding: .utf8) ?? "{}")
            } catch {
                stderr("error: failed to encode JSON output: \(error.localizedDescription)")
            }
        } else {
            stdout(text())
        }
    }

    private func fail(_ error: Error, json: Bool) -> Int {
        let safariError = error as? SafariError
        let message = safariError?.errorDescription ?? error.localizedDescription
        let output = ErrorOutput(error: safariError?.code ?? "error", message: message)

        if json, let data = try? encoder.encode(output), let jsonText = String(data: data, encoding: .utf8) {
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

    public static let helpText = """
    Usage: safari-cli <command> [options]

    Commands:
      status [--json]
      open --url <url> [--new-tab|--new-window] [--activate] [--json]
      tabs [--json]
      active [--json]
      eval --tab <id> --js <script> [--json]
      text [--tab <id>] [--selector <css>] [--json]
      html [--tab <id>] [--selector <css>] [--json]
      click --tab <id> --selector <css> [--json]
      type --tab <id> --selector <css> --text <text> [--clear] [--submit] [--json]
      key --tab <id> --keys <chord> [--json]
      wait [--tab <id>] (--selector <css>|--url-contains <text>|--title-contains <text>) [--timeout <duration>] [--json]
      screenshot --output <path> [--tab <id>|--window <index>] [--json]
      reload --tab <id> [--json]
      back --tab <id> [--json]
      forward --tab <id> [--json]
      close-tab --tab <id> [--json]

    Tab ids come from `safari-cli tabs` and look like w1t2.
    State-changing commands require --tab.
    """
}

private struct OptionalTabOutput: Encodable {
    var tab: SafariTab?
}

private struct ErrorOutput: Encodable {
    var error: String
    var message: String
}
