import Foundation

public protocol SafariScriptRunning: Sendable {
    func run(_ source: String, arguments: [String]) throws -> String
}

public struct AppleScriptRunner: SafariScriptRunning {
    public init() {}

    public func run(_ source: String, arguments: [String] = []) throws -> String {
        #if os(macOS)
        if arguments.isEmpty {
            return try runNative(source)
        }
        return try runOSAScript(source, arguments: arguments)
        #else
        throw SafariError.unsupportedPlatform
        #endif
    }

    #if os(macOS)
    private func runNative(_ source: String) throws -> String {
        guard let script = NSAppleScript(source: source) else {
            throw SafariError.scriptFailed("Failed to compile AppleScript.")
        }

        var errorInfo: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            throw SafariError.scriptFailed(Self.describe(errorInfo))
        }

        return descriptor.stringValue ?? ""
    }

    private func runOSAScript(_ source: String, arguments: [String]) throws -> String {
        let process = Process()
        let stdout = Pipe()
        let stderr = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source, "--"] + arguments
        process.standardOutput = stdout
        process.standardError = stderr

        do {
            try process.run()
        } catch {
            throw SafariError.scriptFailed("Failed to launch osascript: \(error.localizedDescription)")
        }

        process.waitUntilExit()

        let output = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let errorOutput = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            let message = errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            throw SafariError.scriptFailed(message.isEmpty ? output : message)
        }

        return output.trimmingCharacters(in: .newlines)
    }

    private static func describe(_ errorInfo: NSDictionary) -> String {
        if let message = errorInfo[NSAppleScript.errorMessage] as? String {
            return message
        }
        return errorInfo.description
    }
    #endif
}
