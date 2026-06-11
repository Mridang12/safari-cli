import Foundation

public enum SafariError: Error, Equatable, LocalizedError, Sendable {
    case unsupportedPlatform
    case invalidArgument(String)
    case invalidTabIdentifier(String)
    case noActiveTab
    case staleTab(String)
    case tabMismatch(String)
    case selectorNotFound(String)
    case elementNotFound(String)
    case ambiguousMatch(String)
    case timeout(String)
    case scriptFailed(String)
    case screenshotFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedPlatform:
            return "safari-cli only supports macOS."
        case .invalidArgument(let message):
            return message
        case .invalidTabIdentifier(let value):
            return "Invalid tab id '\(value)'. Expected a value like w1t2."
        case .noActiveTab:
            return "No active Safari tab was found."
        case .staleTab(let message):
            return message
        case .tabMismatch(let message):
            return message
        case .selectorNotFound(let selector):
            return "No element matched selector '\(selector)'."
        case .elementNotFound(let handle):
            return "No element matched handle '\(handle)'. Run `safari-cli snapshot` again and retry with a fresh handle."
        case .ambiguousMatch(let message):
            return message
        case .timeout(let message):
            return message
        case .scriptFailed(let message):
            return message
        case .screenshotFailed(let message):
            return message
        }
    }

    public var code: String {
        switch self {
        case .unsupportedPlatform:
            return "unsupported_platform"
        case .invalidArgument:
            return "invalid_argument"
        case .invalidTabIdentifier:
            return "invalid_tab_identifier"
        case .noActiveTab:
            return "no_active_tab"
        case .staleTab:
            return "stale_tab"
        case .tabMismatch:
            return "tab_mismatch"
        case .selectorNotFound:
            return "selector_not_found"
        case .elementNotFound:
            return "element_not_found"
        case .ambiguousMatch:
            return "ambiguous_match"
        case .timeout:
            return "timeout"
        case .scriptFailed:
            return "script_failed"
        case .screenshotFailed:
            return "screenshot_failed"
        }
    }
}
