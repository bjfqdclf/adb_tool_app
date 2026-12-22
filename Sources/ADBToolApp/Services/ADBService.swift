import Foundation

public enum ADBError: LocalizedError, Sendable {
    case adbNotFound
    case commandFailed(code: Int32, message: String)
    case emptyInput

    public var errorDescription: String? {
        switch self {
        case .adbNotFound:
            return "未找到 adb 可执行文件，请在设置中指定 adb 路径或安装 Android Platform-Tools"
        case .commandFailed(_, let message):
            return message.isEmpty ? "ADB 命令执行失败" : message
        case .emptyInput:
            return "请输入要发送的文本"
        }
    }
}

public struct ADBCommandResult: Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String
}

public enum ADBService {
    /// Locate `adb` binary using user preference, standard macOS paths, environment variables, and PATH.
    public static func resolveADBPath(preferredPath: String? = nil) -> String? {
        let fm = FileManager.default

        if let preferred = preferredPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !preferred.isEmpty {
            let expanded = (preferred as NSString).expandingTildeInPath
            if fm.isExecutableFile(atPath: expanded) {
                return expanded
            }
        }

        var candidates: [String] = []
        let home = NSHomeDirectory()
        candidates.append("\(home)/Library/Android/sdk/platform-tools/adb")

        let env = ProcessInfo.processInfo.environment
        if let androidHome = env["ANDROID_HOME"], !androidHome.isEmpty {
            candidates.append("\(androidHome)/platform-tools/adb")
        }
        if let androidSdkRoot = env["ANDROID_SDK_ROOT"], !androidSdkRoot.isEmpty {
            candidates.append("\(androidSdkRoot)/platform-tools/adb")
        }

        candidates.append(contentsOf: [
            "/opt/homebrew/bin/adb",
            "/usr/local/bin/adb",
            "/usr/bin/adb"
        ])

        if let pathEnv = env["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                candidates.append("\(dir)/adb")
            }
        }

        for candidate in candidates {
            if fm.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    /// Escape text so `adb shell input text <escaped>` handles spaces and shell metacharacters reliably.
    public static func escapeForInputText(_ text: String) -> String {
        let shellSpecialChars: Set<Character> = [
            "\\", "\"", "'", "`", "$", "&", "|", ";",
            "(", ")", "<", ">", "*", "?", "[", "]",
            "~", "#", "!", "{", "}"
        ]
        var result = ""
        result.reserveCapacity(text.count + 8)
        for ch in text {
            if ch == " " {
                result.append("%s")
            } else if shellSpecialChars.contains(ch) {
                result.append("\\")
                result.append(ch)
            } else {
                result.append(ch)
            }
        }
        return result
    }

    /// Parse the output of `adb devices -l`.
    public static func parseDevicesOutput(_ output: String) -> [ADBDevice] {
        var devices: [ADBDevice] = []
        let lines = output.components(separatedBy: .newlines)

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("List of devices") || line.hasPrefix("*") {
                continue
            }

            let tokens = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard tokens.count >= 2 else { continue }

            let serial = tokens[0]
            let stateRaw = tokens[1]
            let state = ADBDeviceState(rawValue: stateRaw) ?? .unknown

            var model: String?
            var product: String?
            for token in tokens.dropFirst(2) {
                if token.hasPrefix("model:") {
                    model = String(token.dropFirst("model:".count)).replacingOccurrences(of: "_", with: " ")
                } else if token.hasPrefix("product:") {
                    product = String(token.dropFirst("product:".count))
                }
            }

            let connectionType: ADBConnectionType
            if serial.hasPrefix("emulator-") {
                connectionType = .emulator
            } else if serial.contains(":") {
                connectionType = .wifi
            } else {
                connectionType = .usb
            }

            devices.append(
                ADBDevice(
                    id: serial,
                    state: state,
                    model: model,
                    product: product,
                    connectionType: connectionType
                )
            )
        }

        return devices
    }

    /// Execute an adb command asynchronously without blocking the main thread.
    public static func run(adbPath: String, arguments: [String]) async throws -> ADBCommandResult {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: adbPath)
            process.arguments = arguments

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            try process.run()

            // Read both pipes before waiting to prevent buffer deadlock
            let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()

            let stdout = String(data: stdoutData, encoding: .utf8) ?? ""
            let stderr = String(data: stderrData, encoding: .utf8) ?? ""

            return ADBCommandResult(
                exitCode: process.terminationStatus,
                stdout: stdout.trimmingCharacters(in: .whitespacesAndNewlines),
                stderr: stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }.value
    }

    public static func getVersion(adbPath: String) async -> String? {
        guard let result = try? await run(adbPath: adbPath, arguments: ["version"]),
              result.exitCode == 0 else {
            return nil
        }
        return result.stdout.components(separatedBy: .newlines).first
    }

    public static func listDevices(adbPath: String) async throws -> [ADBDevice] {
        let result = try await run(adbPath: adbPath, arguments: ["devices", "-l"])
        guard result.exitCode == 0 else {
            throw ADBError.commandFailed(code: result.exitCode, message: result.stderr)
        }
        return parseDevicesOutput(result.stdout)
    }

    public static func sendText(
        adbPath: String,
        deviceId: String,
        text: String,
        pressEnter: Bool,
        enterDelayMs: Int
    ) async throws {
        guard !text.isEmpty else {
            throw ADBError.emptyInput
        }

        let escaped = escapeForInputText(text)
        let textRes = try await run(
            adbPath: adbPath,
            arguments: ["-s", deviceId, "shell", "input", "text", escaped]
        )
        guard textRes.exitCode == 0 else {
            let msg = textRes.stderr.isEmpty ? textRes.stdout : textRes.stderr
            throw ADBError.commandFailed(code: textRes.exitCode, message: msg)
        }

        if pressEnter {
            if enterDelayMs > 0 {
                try? await Task.sleep(nanoseconds: UInt64(enterDelayMs) * 1_000_000)
            }
            let enterRes = try await run(
                adbPath: adbPath,
                arguments: ["-s", deviceId, "shell", "input", "keyevent", "66"]
            )
            guard enterRes.exitCode == 0 else {
                let msg = enterRes.stderr.isEmpty ? enterRes.stdout : enterRes.stderr
                throw ADBError.commandFailed(code: enterRes.exitCode, message: msg)
            }
        }
    }

    public static func sendKeyEvent(
        adbPath: String,
        deviceId: String,
        keyCode: Int
    ) async throws {
        let res = try await run(
            adbPath: adbPath,
            arguments: ["-s", deviceId, "shell", "input", "keyevent", String(keyCode)]
        )
        guard res.exitCode == 0 else {
            let msg = res.stderr.isEmpty ? res.stdout : res.stderr
            throw ADBError.commandFailed(code: res.exitCode, message: msg)
        }
    }

    public static func connectWireless(adbPath: String, address: String) async throws -> String {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let res = try await run(adbPath: adbPath, arguments: ["connect", trimmed])
        let output = res.stdout.isEmpty ? res.stderr : res.stdout
        if res.exitCode != 0 || output.lowercased().contains("failed") || output.lowercased().contains("cannot") {
            throw ADBError.commandFailed(code: res.exitCode, message: output)
        }
        return output
    }

    public static func disconnectWireless(adbPath: String, address: String) async throws -> String {
        let res = try await run(adbPath: adbPath, arguments: ["disconnect", address])
        let output = res.stdout.isEmpty ? res.stderr : res.stdout
        if res.exitCode != 0 {
            throw ADBError.commandFailed(code: res.exitCode, message: output)
        }
        return output
    }
}
