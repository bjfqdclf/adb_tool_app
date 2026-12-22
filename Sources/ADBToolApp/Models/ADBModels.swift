import Foundation

public enum ADBDeviceState: String, Codable, Sendable, Hashable {
    case device
    case unauthorized
    case offline
    case unknown

    public var displayName: String {
        switch self {
        case .device: return "已连接"
        case .unauthorized: return "未授权"
        case .offline: return "离线"
        case .unknown: return "未知"
        }
    }

    public var isOnline: Bool {
        self == .device
    }
}

public enum ADBConnectionType: String, Codable, Sendable, Hashable {
    case usb
    case wifi
    case emulator

    public var symbolName: String {
        switch self {
        case .usb: return "cable.connector"
        case .wifi: return "wifi"
        case .emulator: return "laptopcomputer.and.iphone"
        }
    }

    public var displayName: String {
        switch self {
        case .usb: return "USB"
        case .wifi: return "Wi-Fi"
        case .emulator: return "模拟器"
        }
    }
}

public struct ADBDevice: Identifiable, Hashable, Sendable {
    public let id: String
    public let state: ADBDeviceState
    public let model: String?
    public let product: String?
    public let connectionType: ADBConnectionType

    public init(
        id: String,
        state: ADBDeviceState,
        model: String? = nil,
        product: String? = nil,
        connectionType: ADBConnectionType = .usb
    ) {
        self.id = id
        self.state = state
        self.model = model
        self.product = product
        self.connectionType = connectionType
    }

    public var displayTitle: String {
        if let model, !model.isEmpty {
            return model
        }
        return id
    }
}

public struct QuickKey: Identifiable, Hashable, Sendable {
    public let id: Int
    public let title: String
    public let symbolName: String
    public let keyCode: Int

    public init(title: String, symbolName: String, keyCode: Int) {
        self.id = keyCode
        self.title = title
        self.symbolName = symbolName
        self.keyCode = keyCode
    }

    public static let defaults: [QuickKey] = [
        QuickKey(title: "回车", symbolName: "return", keyCode: 66),
        QuickKey(title: "退格", symbolName: "delete.left", keyCode: 67),
        QuickKey(title: "返回", symbolName: "chevron.backward", keyCode: 4),
        QuickKey(title: "主页", symbolName: "house", keyCode: 3),
        QuickKey(title: "切换", symbolName: "square.stack", keyCode: 187),
        QuickKey(title: "息屏", symbolName: "power", keyCode: 26)
    ]
}

public struct SavedSnippet: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var text: String
    public var pressEnter: Bool

    public init(id: UUID = UUID(), title: String, text: String, pressEnter: Bool = true) {
        self.id = id
        self.title = title
        self.text = text
        self.pressEnter = pressEnter
    }
}

public struct LogEntry: Identifiable, Hashable, Sendable {
    public enum Level: Sendable {
        case info
        case success
        case warning
        case error
    }

    public let id: UUID
    public let timestamp: Date
    public let level: Level
    public let message: String

    public init(id: UUID = UUID(), timestamp: Date = Date(), level: Level, message: String) {
        self.id = id
        self.timestamp = timestamp
        self.level = level
        self.message = message
    }
}
