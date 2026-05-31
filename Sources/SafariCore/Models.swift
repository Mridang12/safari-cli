import Foundation

public struct TabID: Codable, Hashable, RawRepresentable, Sendable, CustomStringConvertible {
    public let rawValue: String
    public let windowIndex: Int
    public let tabIndex: Int

    public var description: String { rawValue }

    public init(windowIndex: Int, tabIndex: Int) {
        self.windowIndex = windowIndex
        self.tabIndex = tabIndex
        self.rawValue = "w\(windowIndex)t\(tabIndex)"
    }

    public init?(rawValue: String) {
        guard let parsed = Self.components(from: rawValue) else {
            return nil
        }

        self.init(windowIndex: parsed.windowIndex, tabIndex: parsed.tabIndex)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        guard let id = TabID(rawValue: rawValue) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid tab id '\(rawValue)'"
            )
        }
        self = id
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static func parse(_ rawValue: String) throws -> TabID {
        guard let id = TabID(rawValue: rawValue) else {
            throw SafariError.invalidTabIdentifier(rawValue)
        }
        return id
    }

    private static func components(from rawValue: String) -> (windowIndex: Int, tabIndex: Int)? {
        guard rawValue.first == "w" else {
            return nil
        }

        let remainder = rawValue.dropFirst()
        guard let separator = remainder.firstIndex(of: "t") else {
            return nil
        }

        let windowPart = remainder[..<separator]
        let tabPart = remainder[remainder.index(after: separator)...]
        guard
            let windowIndex = Int(windowPart),
            let tabIndex = Int(tabPart),
            windowIndex > 0,
            tabIndex > 0
        else {
            return nil
        }

        return (windowIndex, tabIndex)
    }
}

public struct SafariStatus: Codable, Equatable, Sendable {
    public var installed: Bool
    public var running: Bool
    public var automation: String
    public var javascriptFromAppleEvents: String

    public init(
        installed: Bool,
        running: Bool,
        automation: String,
        javascriptFromAppleEvents: String
    ) {
        self.installed = installed
        self.running = running
        self.automation = automation
        self.javascriptFromAppleEvents = javascriptFromAppleEvents
    }
}

public struct SafariTab: Codable, Equatable, Sendable {
    public var id: TabID
    public var windowIndex: Int
    public var tabIndex: Int
    public var active: Bool
    public var title: String
    public var url: String

    public init(
        id: TabID,
        windowIndex: Int,
        tabIndex: Int,
        active: Bool,
        title: String,
        url: String
    ) {
        self.id = id
        self.windowIndex = windowIndex
        self.tabIndex = tabIndex
        self.active = active
        self.title = title
        self.url = url
    }
}

public enum OpenDisposition: String, Codable, Sendable {
    case current
    case tab
    case window
}

public enum NavigationAction: String, Codable, Sendable {
    case reload
    case back
    case forward
}

public enum WaitCondition: Equatable, Sendable {
    case selector(String)
    case urlContains(String)
    case titleContains(String)

    public var label: String {
        switch self {
        case .selector(let selector):
            return "selector \(selector)"
        case .urlContains(let text):
            return "url contains \(text)"
        case .titleContains(let text):
            return "title contains \(text)"
        }
    }
}

public struct ElementText: Codable, Equatable, Sendable {
    public var selector: String?
    public var text: String

    public init(selector: String?, text: String) {
        self.selector = selector
        self.text = text
    }
}

public struct ElementHTML: Codable, Equatable, Sendable {
    public var selector: String?
    public var html: String

    public init(selector: String?, html: String) {
        self.selector = selector
        self.html = html
    }
}

public struct ActionResult: Codable, Equatable, Sendable {
    public var action: String
    public var tab: TabID
    public var success: Bool
    public var detail: String?

    public init(action: String, tab: TabID, success: Bool, detail: String?) {
        self.action = action
        self.tab = tab
        self.success = success
        self.detail = detail
    }
}

public struct WaitResult: Codable, Equatable, Sendable {
    public var condition: String
    public var matched: Bool
    public var elapsedSeconds: Double

    public init(condition: String, matched: Bool, elapsedSeconds: Double) {
        self.condition = condition
        self.matched = matched
        self.elapsedSeconds = elapsedSeconds
    }
}

public struct ScreenshotResult: Codable, Equatable, Sendable {
    public var output: String
    public var windowIndex: Int

    public init(output: String, windowIndex: Int) {
        self.output = output
        self.windowIndex = windowIndex
    }
}

public enum KeyModifier: String, Codable, CaseIterable, Sendable {
    case command
    case shift
    case option
    case control

    var appleScriptName: String {
        switch self {
        case .command:
            return "command down"
        case .shift:
            return "shift down"
        case .option:
            return "option down"
        case .control:
            return "control down"
        }
    }
}

public struct KeyChord: Codable, Equatable, Sendable {
    public var key: String
    public var modifiers: [KeyModifier]

    public init(key: String, modifiers: [KeyModifier]) {
        self.key = key
        self.modifiers = modifiers
    }

    public static func parse(_ rawValue: String) throws -> KeyChord {
        let parts = rawValue
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        guard let key = parts.last else {
            throw SafariError.invalidArgument("Missing key chord.")
        }

        var modifiers: [KeyModifier] = []
        for part in parts.dropLast() {
            switch part {
            case "cmd", "command", "meta":
                modifiers.append(.command)
            case "shift":
                modifiers.append(.shift)
            case "opt", "option", "alt":
                modifiers.append(.option)
            case "ctrl", "control":
                modifiers.append(.control)
            default:
                throw SafariError.invalidArgument("Unknown key modifier '\(part)'.")
            }
        }

        return KeyChord(key: key, modifiers: modifiers)
    }
}
