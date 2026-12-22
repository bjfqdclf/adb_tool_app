import AppKit
import Foundation
import SwiftUI

@MainActor
final class ADBViewModel: ObservableObject {
    // MARK: - Device & Connection State
    @Published var devices: [ADBDevice] = []
    @Published var selectedDeviceId: String?
    @Published var isRefreshing = false
    @Published var isSending = false
    @Published var adbVersion: String?
    @Published var resolvedADBPath: String?

    // MARK: - Input State
    @Published var inputText: String = ""
    @Published var pressEnterAfterSend: Bool {
        didSet { UserDefaults.standard.set(pressEnterAfterSend, forKey: Keys.pressEnter) }
    }
    @Published var clearInputAfterSend: Bool {
        didSet { UserDefaults.standard.set(clearInputAfterSend, forKey: Keys.clearAfterSend) }
    }
    @Published var sendToAllDevices: Bool = false

    // MARK: - Window & Preferences
    @Published var isAlwaysOnTop: Bool {
        didSet {
            UserDefaults.standard.set(isAlwaysOnTop, forKey: Keys.alwaysOnTop)
            applyWindowFloatingState()
        }
    }
    @Published var customADBPath: String {
        didSet {
            UserDefaults.standard.set(customADBPath, forKey: Keys.customADBPath)
            refreshADBPath()
        }
    }
    @Published var autoRefreshEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoRefreshEnabled, forKey: Keys.autoRefresh)
            restartAutoRefresh()
        }
    }
    @Published var refreshIntervalSeconds: Double {
        didSet {
            UserDefaults.standard.set(refreshIntervalSeconds, forKey: Keys.refreshInterval)
            restartAutoRefresh()
        }
    }
    @Published var enterDelayMs: Int {
        didSet { UserDefaults.standard.set(enterDelayMs, forKey: Keys.enterDelayMs) }
    }

    // MARK: - History, Snippets & Logs
    @Published var history: [String] = []
    @Published var snippets: [SavedSnippet] = []
    @Published var logs: [LogEntry] = []
    @Published var statusBanner: LogEntry?

    // MARK: - Focus Trigger
    @Published var focusInputTrigger: Int = 0

    private var refreshTask: Task<Void, Never>?

    private enum Keys {
        static let pressEnter = "adb_tool.press_enter"
        static let clearAfterSend = "adb_tool.clear_after_send"
        static let alwaysOnTop = "adb_tool.always_on_top"
        static let customADBPath = "adb_tool.custom_adb_path"
        static let autoRefresh = "adb_tool.auto_refresh"
        static let refreshInterval = "adb_tool.refresh_interval"
        static let enterDelayMs = "adb_tool.enter_delay_ms"
        static let history = "adb_tool.history"
        static let snippets = "adb_tool.snippets"
    }

    init() {
        let ud = UserDefaults.standard
        self.pressEnterAfterSend = ud.object(forKey: Keys.pressEnter) as? Bool ?? true
        self.clearInputAfterSend = ud.object(forKey: Keys.clearAfterSend) as? Bool ?? true
        self.isAlwaysOnTop = ud.object(forKey: Keys.alwaysOnTop) as? Bool ?? false
        self.customADBPath = ud.string(forKey: Keys.customADBPath) ?? ""
        self.autoRefreshEnabled = ud.object(forKey: Keys.autoRefresh) as? Bool ?? true
        let savedInterval = ud.double(forKey: Keys.refreshInterval)
        self.refreshIntervalSeconds = savedInterval > 0 ? savedInterval : 2.0
        let savedDelay = ud.object(forKey: Keys.enterDelayMs) as? Int
        self.enterDelayMs = savedDelay ?? 150

        self.history = ud.stringArray(forKey: Keys.history) ?? []
        if let data = ud.data(forKey: Keys.snippets),
           let decoded = try? JSONDecoder().decode([SavedSnippet].self, from: data) {
            self.snippets = decoded
        } else {
            self.snippets = []
        }

        refreshADBPath()
        restartAutoRefresh()
    }

    deinit {
        refreshTask?.cancel()
    }

    var onlineDevices: [ADBDevice] {
        devices.filter { $0.state.isOnline }
    }

    var selectedDevice: ADBDevice? {
        devices.first(where: { $0.id == selectedDeviceId })
    }

    var hasNonASCIIChars: Bool {
        !inputText.isEmpty && !inputText.allSatisfy { $0.isASCII }
    }

    // MARK: - ADB Path & Discovery

    func refreshADBPath() {
        resolvedADBPath = ADBService.resolveADBPath(preferredPath: customADBPath)
        Task {
            if let path = resolvedADBPath {
                adbVersion = await ADBService.getVersion(adbPath: path)
                await refreshDevices(silent: true)
            } else {
                adbVersion = nil
                devices = []
                selectedDeviceId = nil
                recordLog(.error, "未找到 adb，请点击右上角设置指定路径")
            }
        }
    }

    func restartAutoRefresh() {
        refreshTask?.cancel()
        guard autoRefreshEnabled else { return }

        let interval = max(1.0, refreshIntervalSeconds)
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshDevices(silent: true)
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    func refreshDevices(silent: Bool = false) async {
        guard let adbPath = resolvedADBPath else {
            if !silent {
                recordLog(.error, ADBError.adbNotFound.localizedDescription)
            }
            return
        }

        if !silent { isRefreshing = true }
        defer { if !silent { isRefreshing = false } }

        do {
            let fetched = try await ADBService.listDevices(adbPath: adbPath)
            let previousSelection = selectedDeviceId
            self.devices = fetched

            if let prev = previousSelection, fetched.contains(where: { $0.id == prev }) {
                self.selectedDeviceId = prev
            } else if let firstOnline = fetched.first(where: { $0.state.isOnline }) {
                self.selectedDeviceId = firstOnline.id
            } else {
                self.selectedDeviceId = fetched.first?.id
            }

            if !silent {
                recordLog(.info, "已刷新设备：共 \(fetched.count) 台（在线 \(onlineDevices.count) 台）")
            }
        } catch {
            if !silent {
                recordLog(.error, "获取设备失败：\(error.localizedDescription)")
            }
        }
    }

    // MARK: - Sending Text & Key Events

    func sendCurrentInput() {
        let text = inputText
        sendText(text, pressEnter: pressEnterAfterSend, clearOnSuccess: clearInputAfterSend)
    }

    func sendClipboardText() {
        guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            recordLog(.warning, "剪贴板为空")
            return
        }
        sendText(text, pressEnter: pressEnterAfterSend, clearOnSuccess: false)
    }

    func sendText(_ text: String, pressEnter: Bool, clearOnSuccess: Bool = false) {
        guard let adbPath = resolvedADBPath else {
            recordLog(.error, ADBError.adbNotFound.localizedDescription)
            return
        }

        guard !text.isEmpty else {
            recordLog(.warning, "请输入要发送的文本")
            return
        }

        let targetDevices = resolveTargetDevices()
        guard !targetDevices.isEmpty else {
            recordLog(.warning, "请先连接并选择一个在线设备")
            return
        }

        isSending = true
        let delay = enterDelayMs

        Task {
            defer { isSending = false }
            var succeededCount = 0
            var lastError: String?

            for device in targetDevices {
                do {
                    try await ADBService.sendText(
                        adbPath: adbPath,
                        deviceId: device.id,
                        text: text,
                        pressEnter: pressEnter,
                        enterDelayMs: delay
                    )
                    succeededCount += 1
                } catch {
                    lastError = "\(device.displayTitle): \(error.localizedDescription)"
                }
            }

            if succeededCount > 0 {
                addToHistory(text)
                if clearOnSuccess {
                    inputText = ""
                }
                let enterSuffix = pressEnter ? " + 回车" : ""
                let targetDesc = targetDevices.count == 1 ? targetDevices[0].displayTitle : "\(succeededCount)/\(targetDevices.count) 台设备"
                recordLog(.success, "已发送到 \(targetDesc)：\"\(text)\"\(enterSuffix)")
            }

            if let err = lastError {
                recordLog(.error, "发送失败：\(err)")
            }
        }
    }

    func sendKeyEvent(_ key: QuickKey) {
        guard let adbPath = resolvedADBPath else {
            recordLog(.error, ADBError.adbNotFound.localizedDescription)
            return
        }

        let targetDevices = resolveTargetDevices()
        guard !targetDevices.isEmpty else {
            recordLog(.warning, "请先连接并选择一个在线设备")
            return
        }

        Task {
            var ok = 0
            for device in targetDevices {
                do {
                    try await ADBService.sendKeyEvent(adbPath: adbPath, deviceId: device.id, keyCode: key.keyCode)
                    ok += 1
                } catch {
                    recordLog(.error, "按键 [\(key.title)] 失败：\(error.localizedDescription)")
                }
            }
            if ok > 0 {
                let targetDesc = targetDevices.count == 1 ? targetDevices[0].displayTitle : "\(ok) 台设备"
                recordLog(.success, "已发送按键 [\(key.title)] 到 \(targetDesc)")
            }
        }
    }

    private func resolveTargetDevices() -> [ADBDevice] {
        if sendToAllDevices {
            return onlineDevices
        }
        if let selected = selectedDevice, selected.state.isOnline {
            return [selected]
        }
        return []
    }

    // MARK: - Wireless ADB

    func connectWireless(address: String) async -> Bool {
        guard let adbPath = resolvedADBPath else {
            recordLog(.error, ADBError.adbNotFound.localizedDescription)
            return false
        }
        do {
            let output = try await ADBService.connectWireless(adbPath: adbPath, address: address)
            recordLog(.success, "无线连接成功：\(output)")
            await refreshDevices(silent: true)
            return true
        } catch {
            recordLog(.error, "无线连接失败：\(error.localizedDescription)")
            return false
        }
    }

    func disconnectWireless(deviceId: String) {
        guard let adbPath = resolvedADBPath else { return }
        Task {
            do {
                let output = try await ADBService.disconnectWireless(adbPath: adbPath, address: deviceId)
                recordLog(.info, "已断开无线设备：\(output)")
                await refreshDevices(silent: true)
            } catch {
                recordLog(.error, "断开失败：\(error.localizedDescription)")
            }
        }
    }

    // MARK: - History & Snippets

    func addToHistory(_ text: String) {
        history.removeAll { $0 == text }
        history.insert(text, at: 0)
        if history.count > 20 {
            history = Array(history.prefix(20))
        }
        UserDefaults.standard.set(history, forKey: Keys.history)
    }

    func clearHistory() {
        history.removeAll()
        UserDefaults.standard.set(history, forKey: Keys.history)
    }

    func addSnippet(title: String, text: String, pressEnter: Bool = true) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        let displayTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? trimmedText : title
        snippets.append(SavedSnippet(title: displayTitle, text: trimmedText, pressEnter: pressEnter))
        persistSnippets()
    }

    func deleteSnippet(_ snippet: SavedSnippet) {
        snippets.removeAll { $0.id == snippet.id }
        persistSnippets()
    }

    private func persistSnippets() {
        if let data = try? JSONEncoder().encode(snippets) {
            UserDefaults.standard.set(data, forKey: Keys.snippets)
        }
    }

    // MARK: - Logging & Window Helpers

    func recordLog(_ level: LogEntry.Level, _ message: String) {
        let entry = LogEntry(level: level, message: message)
        statusBanner = entry
        logs.insert(entry, at: 0)
        if logs.count > 50 {
            logs = Array(logs.prefix(50))
        }
    }

    func clearLogs() {
        logs.removeAll()
        statusBanner = nil
    }

    func applyWindowFloatingState() {
        for window in NSApplication.shared.windows {
            window.level = isAlwaysOnTop ? .floating : .normal
        }
    }

    func triggerFocusInput() {
        focusInputTrigger += 1
    }
}
