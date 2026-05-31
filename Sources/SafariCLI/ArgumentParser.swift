import Foundation
import SafariCore

public struct ParsedArguments: Equatable {
    public var command: String
    public var options: [String: String]
    public var positionals: [String]

    public static func parse(_ arguments: [String]) throws -> ParsedArguments {
        guard let command = arguments.first, !command.hasPrefix("--") else {
            throw SafariError.invalidArgument("Missing command. Run `safari-cli --help` for usage.")
        }

        var options: [String: String] = [:]
        var positionals: [String] = []
        var index = arguments.index(after: arguments.startIndex)

        while index < arguments.endIndex {
            let argument = arguments[index]
            if argument == "--" {
                positionals.append(contentsOf: arguments[arguments.index(after: index)...])
                break
            }

            if argument.hasPrefix("--") {
                let rawOption = String(argument.dropFirst(2))
                if let equals = rawOption.firstIndex(of: "=") {
                    let name = String(rawOption[..<equals])
                    let value = String(rawOption[rawOption.index(after: equals)...])
                    options[name] = value
                } else if index + 1 < arguments.endIndex, !arguments[index + 1].hasPrefix("--") {
                    options[rawOption] = arguments[index + 1]
                    index += 1
                } else {
                    options[rawOption] = "true"
                }
            } else {
                positionals.append(argument)
            }

            index += 1
        }

        return ParsedArguments(command: command, options: options, positionals: positionals)
    }

    public func flag(_ name: String) -> Bool {
        options[name] == "true"
    }

    public func value(_ name: String) -> String? {
        guard let value = options[name], value != "true" else {
            return nil
        }
        return value
    }
}
