#if os(macOS)
import Foundation
import Synchronization

/// A failed command.
public struct ShellError: Error, CustomStringConvertible {
    /// The command, tool and arguments joined.
    public let command: String
    /// The exit status.
    public let status: Int32
    /// What the command printed.
    public let output: String

    public var description: String {
        "`\(command)` exited with \(status)\n\(output)"
    }
}

/// Runs command-line tools.
public enum Shell {

    /// Runs a tool and returns its output, throwing on a non-zero exit.
    ///
    /// - Parameter tool: The tool's path.
    /// - Parameter arguments: The arguments.
    /// - Parameter environment: Variables added to the process's environment.
    /// - Parameter echo: Whether the output streams to the console as it comes.
    @discardableResult
    public static func run(_ tool: String, _ arguments: [String], environment: [String: String] = [:], echo: Bool = false) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        let collected = Mutex(Data())
        let handle = pipe.fileHandleForReading
        handle.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            collected.withLock { $0.append(data) }
            if echo {
                FileHandle.standardOutput.write(data)
            }
        }

        try process.run()
        process.waitUntilExit()
        handle.readabilityHandler = nil
        let rest = handle.readDataToEndOfFile()
        let output = collected.withLock { String(decoding: $0 + rest, as: UTF8.self) }
        guard process.terminationStatus == 0 else {
            throw ShellError(command: ([tool] + arguments).joined(separator: " "), status: process.terminationStatus, output: output)
        }
        return output
    }

    /// Runs `xcrun <tool> …`.
    @discardableResult
    public static func xcrun(_ arguments: [String], environment: [String: String] = [:], echo: Bool = false) throws -> String {
        try run("/usr/bin/xcrun", arguments, environment: environment, echo: echo)
    }

    /// Runs `xcrun simctl …`.
    @discardableResult
    public static func simctl(_ arguments: [String]) throws -> String {
        try xcrun(["simctl"] + arguments)
    }
}
#endif
