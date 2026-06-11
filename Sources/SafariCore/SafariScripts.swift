import Foundation

enum SafariScripts {
    static let status = #"""
set installedText to "false"
try
    set _ to POSIX path of (path to application "Safari")
    set installedText to "true"
end try

set runningText to "false"
try
    set runningText to do shell script "/usr/bin/pgrep -qx Safari && echo true || echo false"
end try

set jsStatus to "unknown"
if runningText is "true" then
    try
        tell application "Safari"
            if (count of windows) > 0 then
                set _ to do JavaScript "1 + 1" in current tab of window 1
                set jsStatus to "enabled"
            end if
        end tell
    on error
        set jsStatus to "disabled"
    end try
end if

return "{\"installed\":" & installedText & ",\"running\":" & runningText & ",\"automation\":\"available\",\"javascriptFromAppleEvents\":\"" & jsStatus & "\"}"
"""#

    static let listTabs = jsonHelpers + #"""

return my safariTabsJSON()

on safariTabsJSON()
    tell application "Safari"
        if not running then return "[]"
        set rows to {}
        set observedAt to ""
        try
            set observedAt to do shell script "/bin/date -u +%Y-%m-%dT%H:%M:%SZ"
        end try

        repeat with wi from 1 to count of windows
            set activeTabIndex to 0
            set windowFrontIndex to 0
            try
                set activeTabIndex to index of current tab of window wi
            end try
            try
                set windowFrontIndex to index of window wi
            end try

            repeat with ti from 1 to count of tabs of window wi
                set theTab to tab ti of window wi
                set theTitle to ""
                set theURL to ""
                try
                    set theTitle to name of theTab as text
                end try
                try
                    set theURL to URL of theTab as text
                end try

                set activeText to "false"
                if windowFrontIndex is 1 and ti is activeTabIndex then set activeText to "true"
                set tabID to "w" & wi & "t" & ti
                set fingerprintText to theURL & " | " & theTitle
                set rowJSON to "{\"id\":\"" & tabID & "\",\"windowIndex\":" & wi & ",\"tabIndex\":" & ti & ",\"active\":" & activeText & ",\"title\":\"" & my jsonEscape(theTitle) & "\",\"url\":\"" & my jsonEscape(theURL) & "\",\"observedAt\":\"" & my jsonEscape(observedAt) & "\",\"fingerprint\":\"" & my jsonEscape(fingerprintText) & "\"}"
                set end of rows to rowJSON
            end repeat
        end repeat
    end tell

    return "[" & my joinList(rows, ",") & "]"
end safariTabsJSON
"""#

    static let openURL = #"""
on run argv
    set theURL to item 1 of argv
    set disposition to item 2 of argv
    set shouldActivate to item 3 of argv

    tell application "Safari"
        if shouldActivate is "true" then activate

        if disposition is "window" then
            make new document with properties {URL:theURL}
        else if disposition is "tab" then
            if (count of windows) is 0 then
                make new document with properties {URL:theURL}
            else
                tell window 1
                    set newTab to make new tab with properties {URL:theURL}
                    set current tab to newTab
                end tell
            end if
        else
            if (count of windows) is 0 then
                make new document with properties {URL:theURL}
            else
                set URL of current tab of window 1 to theURL
            end if
        end if

        if shouldActivate is "true" then
            try
                set index of front window to 1
            end try
            activate
        end if
    end tell

    return "ok"
end run
"""#

    static let doJavaScript = #"""
on run argv
    set windowIndex to (item 1 of argv) as integer
    set tabIndex to (item 2 of argv) as integer
    set jsSource to item 3 of argv

    tell application "Safari"
        if not running then error "Safari is not running."
        set targetTab to tab tabIndex of window windowIndex
        set resultValue to ""
        set resultValue to do JavaScript jsSource in targetTab
        try
            if resultValue is missing value then return ""
        end try
        try
            return resultValue as text
        on error
            return ""
        end try
    end tell
end run
"""#

    static let activateTab = #"""
on run argv
    set windowIndex to (item 1 of argv) as integer
    set tabIndex to (item 2 of argv) as integer

    tell application "Safari"
        if not running then error "Safari is not running."
        set current tab of window windowIndex to tab tabIndex of window windowIndex
        set index of window windowIndex to 1
        activate
    end tell

    return "ok"
end run
"""#

    static let activateWindow = #"""
on run argv
    set windowIndex to (item 1 of argv) as integer

    tell application "Safari"
        if not running then error "Safari is not running."
        set index of window windowIndex to 1
        activate
    end tell

    return "ok"
end run
"""#

    static let closeTab = #"""
on run argv
    set windowIndex to (item 1 of argv) as integer
    set tabIndex to (item 2 of argv) as integer

    tell application "Safari"
        if not running then error "Safari is not running."
        close tab tabIndex of window windowIndex
    end tell

    return "ok"
end run
"""#

    static let windowBounds = #"""
on run argv
    set windowIndex to (item 1 of argv) as integer

    tell application "Safari"
        if not running then error "Safari is not running."
        set b to bounds of window windowIndex
    end tell

    return (item 1 of b as text) & "," & (item 2 of b as text) & "," & (item 3 of b as text) & "," & (item 4 of b as text)
end run
"""#

    static func keyStroke(_ chord: KeyChord) throws -> String {
        let action: String
        if let keyCode = keyCode(for: chord.key) {
            action = "key code \(keyCode)"
        } else if chord.key.count == 1 {
            action = "keystroke \(appleScriptString(chord.key))"
        } else {
            throw SafariError.invalidArgument("Unknown key '\(chord.key)'.")
        }

        let modifierList = chord.modifiers.map(\.appleScriptName).joined(separator: ", ")
        let usingClause = modifierList.isEmpty ? "" : " using {\(modifierList)}"

        return #"""
on run argv
    set windowIndex to (item 1 of argv) as integer
    set tabIndex to (item 2 of argv) as integer

    tell application "Safari"
        if not running then error "Safari is not running."
        set current tab of window windowIndex to tab tabIndex of window windowIndex
        set index of window windowIndex to 1
        activate
    end tell

    tell application "System Events"
        tell process "Safari"
            set frontmost to true
            \#(action)\#(usingClause)
        end tell
    end tell

    return "ok"
end run
"""#
    }

    private static let jsonHelpers = #"""
on replaceText(find, replacement, sourceText)
    set oldDelimiters to AppleScript's text item delimiters
    set AppleScript's text item delimiters to find
    set textItems to text items of sourceText
    set AppleScript's text item delimiters to replacement
    set newText to textItems as text
    set AppleScript's text item delimiters to oldDelimiters
    return newText
end replaceText

on jsonEscape(sourceText)
    set escaped to sourceText as text
    set escaped to my replaceText("\\", "\\\\", escaped)
    set escaped to my replaceText("\"", "\\\"", escaped)
    set escaped to my replaceText(tab, "\\t", escaped)
    set escaped to my replaceText(linefeed, "\\n", escaped)
    set escaped to my replaceText(return, "\\r", escaped)
    return escaped
end jsonEscape

on joinList(theList, delimiter)
    set oldDelimiters to AppleScript's text item delimiters
    set AppleScript's text item delimiters to delimiter
    set joinedText to theList as text
    set AppleScript's text item delimiters to oldDelimiters
    return joinedText
end joinList
"""#

    private static func keyCode(for key: String) -> Int? {
        switch key {
        case "return", "enter":
            return 36
        case "tab":
            return 48
        case "escape", "esc":
            return 53
        case "delete", "backspace":
            return 51
        case "forward-delete":
            return 117
        case "up":
            return 126
        case "down":
            return 125
        case "left":
            return 123
        case "right":
            return 124
        case "space":
            return 49
        default:
            return nil
        }
    }

    private static func appleScriptString(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}
