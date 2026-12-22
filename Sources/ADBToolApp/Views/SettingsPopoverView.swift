import AppKit
import SwiftUI

struct SettingsPopoverView: View {
    @ObservedObject var viewModel: ADBViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("偏好设置")
                .font(.headline)

            // ADB path section
            VStack(alignment: .leading, spacing: 6) {
                Text("ADB 可执行文件路径")
                    .font(.subheadline.weight(.medium))

                HStack(spacing: 6) {
                    TextField("自动检测（留空）", text: $viewModel.customADBPath)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))

                    Button("浏览...") {
                        pickADBExecutable()
                    }
                }

                if let resolved = viewModel.resolvedADBPath {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("当前使用：\(resolved)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if let ver = viewModel.adbVersion {
                            Text(ver)
                                .font(.caption2)
                                .foregroundColor(.green)
                        }
                    }
                } else {
                    Text("未找到可用的 adb，请点击「浏览...」手动选择")
                        .font(.caption2)
                        .foregroundColor(.red)
                }
            }

            Divider()

            // Refresh settings
            VStack(alignment: .leading, spacing: 8) {
                Toggle("自动轮询设备状态", isOn: $viewModel.autoRefreshEnabled)
                    .toggleStyle(.checkbox)

                HStack {
                    Text("轮询间隔")
                        .font(.subheadline)
                    Spacer()
                    Stepper(
                        value: $viewModel.refreshIntervalSeconds,
                        in: 1...10,
                        step: 1
                    ) {
                        Text("\(Int(viewModel.refreshIntervalSeconds)) 秒")
                            .font(.subheadline.monospacedDigit())
                    }
                    .disabled(!viewModel.autoRefreshEnabled)
                }

                HStack {
                    Text("回车延迟")
                        .font(.subheadline)
                    Spacer()
                    Stepper(
                        value: $viewModel.enterDelayMs,
                        in: 0...1000,
                        step: 50
                    ) {
                        Text("\(viewModel.enterDelayMs) ms")
                            .font(.subheadline.monospacedDigit())
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 340)
    }

    private func pickADBExecutable() {
        let panel = NSOpenPanel()
        panel.title = "选择 adb 可执行文件"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        if let defaultDir = URL(string: "file://\(NSHomeDirectory())/Library/Android/sdk/platform-tools") {
            panel.directoryURL = defaultDir
        }
        if panel.runModal() == .OK, let url = panel.url {
            viewModel.customADBPath = url.path
        }
    }
}
