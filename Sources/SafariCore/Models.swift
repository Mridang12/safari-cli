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
    public var observedAt: String?
    public var fingerprint: String?

    public init(
        id: TabID,
        windowIndex: Int,
        tabIndex: Int,
        active: Bool,
        title: String,
        url: String,
        observedAt: String? = nil,
        fingerprint: String? = nil
    ) {
        self.id = id
        self.windowIndex = windowIndex
        self.tabIndex = tabIndex
        self.active = active
        self.title = title
        self.url = url
        self.observedAt = observedAt
        self.fingerprint = fingerprint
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
    case element(String)
    case urlContains(String)
    case titleContains(String)
    case text(String)
    case loaded
    case domChanged(String)
    case modalOpen
    case modalClosed
    case cartCountChanged(String)
    case resultsChanged(String)
    case networkIdle(TimeInterval)

    public var label: String {
        switch self {
        case .selector(let selector):
            return "selector \(selector)"
        case .element(let handle):
            return "element \(handle)"
        case .urlContains(let text):
            return "url contains \(text)"
        case .titleContains(let text):
            return "title contains \(text)"
        case .text(let text):
            return "text \(text)"
        case .loaded:
            return "document loaded"
        case .domChanged(let signature):
            return "DOM changed since \(signature)"
        case .modalOpen:
            return "modal open"
        case .modalClosed:
            return "modal closed"
        case .cartCountChanged(let count):
            return "cart count changed since \(count)"
        case .resultsChanged(let snapshotID):
            return "results changed since \(snapshotID)"
        case .networkIdle(let idle):
            return "network idle for \(idle)s"
        }
    }
}

public enum SnapshotType: String, Codable, CaseIterable, Sendable {
    case all
    case interactive
    case links
    case forms
    case cards
    case prices
    case headings
}

public enum ExtractType: String, Codable, CaseIterable, Sendable {
    case links
    case forms
    case cards
    case controls
    case customizations
    case cart
    case prices
    case tables
}

public enum TextMatchMode: String, Codable, Sendable {
    case exact
    case contains
    case prefix
    case regex
}

public struct PageInfo: Codable, Equatable, Sendable {
    public var title: String
    public var url: String
    public var readyState: String
    public var textSignature: String?

    public init(title: String, url: String, readyState: String, textSignature: String? = nil) {
        self.title = title
        self.url = url
        self.readyState = readyState
        self.textSignature = textSignature
    }
}

public struct ElementRect: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct SnapshotElement: Codable, Equatable, Sendable {
    public var handle: String
    public var role: String
    public var tag: String
    public var text: String
    public var name: String?
    public var href: String?
    public var value: String?
    public var placeholder: String?
    public var inputType: String?
    public var checked: Bool?
    public var disabled: Bool
    public var rect: ElementRect?
    public var selector: String?
    public var nextActions: [String]

    public init(
        handle: String,
        role: String,
        tag: String,
        text: String,
        name: String? = nil,
        href: String? = nil,
        value: String? = nil,
        placeholder: String? = nil,
        inputType: String? = nil,
        checked: Bool? = nil,
        disabled: Bool = false,
        rect: ElementRect? = nil,
        selector: String? = nil,
        nextActions: [String] = []
    ) {
        self.handle = handle
        self.role = role
        self.tag = tag
        self.text = text
        self.name = name
        self.href = href
        self.value = value
        self.placeholder = placeholder
        self.inputType = inputType
        self.checked = checked
        self.disabled = disabled
        self.rect = rect
        self.selector = selector
        self.nextActions = nextActions
    }
}

public struct PageSnapshot: Codable, Equatable, Sendable {
    public var ok: Bool
    public var tab: TabID
    public var snapshotID: String
    public var page: PageInfo
    public var totalCandidateCount: Int?
    public var omittedCount: Int?
    public var responseBudgetChars: Int?
    public var items: [SnapshotElement]
    public var warnings: [String]
    public var nextActions: [String]

    public init(
        ok: Bool,
        tab: TabID,
        snapshotID: String,
        page: PageInfo,
        totalCandidateCount: Int? = nil,
        omittedCount: Int? = nil,
        responseBudgetChars: Int? = nil,
        items: [SnapshotElement],
        warnings: [String],
        nextActions: [String]
    ) {
        self.ok = ok
        self.tab = tab
        self.snapshotID = snapshotID
        self.page = page
        self.totalCandidateCount = totalCandidateCount
        self.omittedCount = omittedCount
        self.responseBudgetChars = responseBudgetChars
        self.items = items
        self.warnings = warnings
        self.nextActions = nextActions
    }
}

public struct ExtractResult: Codable, Equatable, Sendable {
    public var ok: Bool
    public var tab: TabID
    public var type: ExtractType
    public var page: PageInfo
    public var omittedCount: Int?
    public var responseBudgetChars: Int?
    public var items: [ExtractItem]
    public var warnings: [String]
    public var nextActions: [String]

    public init(
        ok: Bool,
        tab: TabID,
        type: ExtractType,
        page: PageInfo,
        omittedCount: Int? = nil,
        responseBudgetChars: Int? = nil,
        items: [ExtractItem],
        warnings: [String],
        nextActions: [String]
    ) {
        self.ok = ok
        self.tab = tab
        self.type = type
        self.page = page
        self.omittedCount = omittedCount
        self.responseBudgetChars = responseBudgetChars
        self.items = items
        self.warnings = warnings
        self.nextActions = nextActions
    }
}

public struct ExtractItem: Codable, Equatable, Sendable {
    public var handle: String?
    public var kind: String
    public var title: String?
    public var text: String
    public var href: String?
    public var price: String?
    public var rating: String?
    public var fields: [FormField]?
    public var rows: [[String: String]]?
    public var options: [ChoiceOption]?
    public var group: String?
    public var inputType: String?
    public var value: String?
    public var checked: Bool?
    public var state: String?
    public var required: Bool?
    public var optional: Bool?
    public var selected: [String]?
    public var selectionState: String?
    public var optionCount: Int?
    public var omittedOptionCount: Int?
    public var selectionLimit: String?
    public var actionRole: String?
    public var dangerous: Bool?
    public var nextActions: [String]

    public init(
        handle: String?,
        kind: String,
        title: String? = nil,
        text: String,
        href: String? = nil,
        price: String? = nil,
        rating: String? = nil,
        fields: [FormField]? = nil,
        rows: [[String: String]]? = nil,
        options: [ChoiceOption]? = nil,
        group: String? = nil,
        inputType: String? = nil,
        value: String? = nil,
        checked: Bool? = nil,
        state: String? = nil,
        required: Bool? = nil,
        optional: Bool? = nil,
        selected: [String]? = nil,
        selectionState: String? = nil,
        optionCount: Int? = nil,
        omittedOptionCount: Int? = nil,
        selectionLimit: String? = nil,
        actionRole: String? = nil,
        dangerous: Bool? = nil,
        nextActions: [String] = []
    ) {
        self.handle = handle
        self.kind = kind
        self.title = title
        self.text = text
        self.href = href
        self.price = price
        self.rating = rating
        self.fields = fields
        self.rows = rows
        self.options = options
        self.group = group
        self.inputType = inputType
        self.value = value
        self.checked = checked
        self.state = state
        self.required = required
        self.optional = optional
        self.selected = selected
        self.selectionState = selectionState
        self.optionCount = optionCount
        self.omittedOptionCount = omittedOptionCount
        self.selectionLimit = selectionLimit
        self.actionRole = actionRole
        self.dangerous = dangerous
        self.nextActions = nextActions
    }
}

public struct ChoiceOption: Codable, Equatable, Sendable {
    public var handle: String?
    public var label: String
    public var inputType: String?
    public var checked: Bool?
    public var state: String?
    public var value: String?
    public var price: String?
    public var disabled: Bool?
    public var actionRole: String?
    public var dangerous: Bool?

    public init(
        handle: String? = nil,
        label: String,
        inputType: String? = nil,
        checked: Bool? = nil,
        state: String? = nil,
        value: String? = nil,
        price: String? = nil,
        disabled: Bool? = nil,
        actionRole: String? = nil,
        dangerous: Bool? = nil
    ) {
        self.handle = handle
        self.label = label
        self.inputType = inputType
        self.checked = checked
        self.state = state
        self.value = value
        self.price = price
        self.disabled = disabled
        self.actionRole = actionRole
        self.dangerous = dangerous
    }
}

public struct FormField: Codable, Equatable, Sendable {
    public var handle: String
    public var label: String
    public var tag: String
    public var inputType: String?
    public var placeholder: String?
    public var value: String?
    public var required: Bool

    public init(
        handle: String,
        label: String,
        tag: String,
        inputType: String? = nil,
        placeholder: String? = nil,
        value: String? = nil,
        required: Bool = false
    ) {
        self.handle = handle
        self.label = label
        self.tag = tag
        self.inputType = inputType
        self.placeholder = placeholder
        self.value = value
        self.required = required
    }
}

public struct TextMatchResult: Codable, Equatable, Sendable {
    public var ok: Bool
    public var tab: TabID
    public var query: String
    public var match: TextMatchMode
    public var items: [SnapshotElement]
    public var warnings: [String]
    public var nextActions: [String]

    public init(
        ok: Bool,
        tab: TabID,
        query: String,
        match: TextMatchMode,
        items: [SnapshotElement],
        warnings: [String],
        nextActions: [String]
    ) {
        self.ok = ok
        self.tab = tab
        self.query = query
        self.match = match
        self.items = items
        self.warnings = warnings
        self.nextActions = nextActions
    }
}

public struct ElementText: Codable, Equatable, Sendable {
    public var selector: String?
    public var element: String?
    public var text: String

    public init(selector: String?, element: String? = nil, text: String) {
        self.selector = selector
        self.element = element
        self.text = text
    }
}

public struct ElementHTML: Codable, Equatable, Sendable {
    public var selector: String?
    public var element: String?
    public var html: String

    public init(selector: String?, element: String? = nil, html: String) {
        self.selector = selector
        self.element = element
        self.html = html
    }
}

public struct ActionResult: Codable, Equatable, Sendable {
    public var action: String
    public var tab: TabID
    public var success: Bool
    public var detail: String?
    public var currentTab: SafariTab?
    public var observation: PageObservation?

    public init(
        action: String,
        tab: TabID,
        success: Bool,
        detail: String?,
        currentTab: SafariTab? = nil,
        observation: PageObservation? = nil
    ) {
        self.action = action
        self.tab = tab
        self.success = success
        self.detail = detail
        self.currentTab = currentTab
        self.observation = observation
    }
}

public struct PageObservation: Codable, Equatable, Sendable {
    public var title: String?
    public var url: String?
    public var readyState: String?
    public var textSignature: String?
    public var topDialogTitle: String?
    public var topDialogText: String?
    public var cartCountText: String?
    public var cartSummary: String?

    public init(
        title: String? = nil,
        url: String? = nil,
        readyState: String? = nil,
        textSignature: String? = nil,
        topDialogTitle: String? = nil,
        topDialogText: String? = nil,
        cartCountText: String? = nil,
        cartSummary: String? = nil
    ) {
        self.title = title
        self.url = url
        self.readyState = readyState
        self.textSignature = textSignature
        self.topDialogTitle = topDialogTitle
        self.topDialogText = topDialogText
        self.cartCountText = cartCountText
        self.cartSummary = cartSummary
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
