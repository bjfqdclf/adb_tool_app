import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct ADBToolApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var viewModel = ADBViewModel()

    var body: some Scene {
        WindowGroup("ADB 快捷输入") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 640, minHeight: 440)
                .onAppear {
                    viewModel.applyWindowFloatingState()
                }
        }
        .defaultSize(width: 760, height: 500)
        .commands {
            CommandMenu("ADB 操作") {
                Button("刷新设备列表") {
                    Task { await viewModel.refreshDevices(silent: false) }
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("聚焦输入框") {
                    viewModel.triggerFocusInput()
                }
                .keyboardShortcut("l", modifiers: .command)

                Button("发送剪贴板内容") {
                    viewModel.sendClipboardText()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Divider()

                Toggle("窗口置顶", isOn: $viewModel.isAlwaysOnTop)
                    .keyboardShortcut("t", modifiers: .command)

                Toggle("发送后自动回车", isOn: $viewModel.pressEnterAfterSend)
                    .keyboardShortcut(.return, modifiers: [.command, .shift])
            }
        }
    }
}
