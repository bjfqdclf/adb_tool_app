import SwiftUI

struct QuickInputView: View {
    @ObservedObject var viewModel: ADBViewModel
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Target header
            HStack {
                Label("快捷输入", systemImage: "keyboard")
                    .font(.headline)

                Spacer()

                targetBadge
            }

            // Input bar
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    TextField("输入文字后按回车发送...", text: $viewModel.inputText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .focused($isInputFocused)
                        .onSubmit {
                            viewModel.sendCurrentInput()
                        }

                    if !viewModel.inputText.isEmpty {
                        Button {
                            viewModel.inputText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("清空输入")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(
                            isInputFocused ? Color.accentColor : Color.secondary.opacity(0.28),
                            lineWidth: isInputFocused ? 1.5 : 1
                        )
                )

                Button {
                    viewModel.sendCurrentInput()
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.isSending {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "paperplane.fill")
                        }
                        Text("发送")
                    }
                    .frame(minWidth: 64)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!canSend)
            }

            if viewModel.hasNonASCIIChars {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(.orange)
                    Text("提示：原生 adb shell input text 仅支持 ASCII 字符（英文/数字/符号），中文可能无法被 Android 接收。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            // Options row
            HStack(spacing: 16) {
                Toggle("发送后自动回车", isOn: $viewModel.pressEnterAfterSend)
                    .toggleStyle(.checkbox)
                    .font(.subheadline)

                Toggle("发送后清空", isOn: $viewModel.clearInputAfterSend)
                    .toggleStyle(.checkbox)
                    .font(.subheadline)

                Spacer()

                Button {
                    viewModel.sendClipboardText()
                } label: {
                    Label("发送剪贴板", systemImage: "doc.on.clipboard")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!hasOnlineTarget || viewModel.isSending)
                .help("直接将当前 Mac 剪贴板文本发送到设备 (⌘⇧V)")
            }

            Divider()

            // Quick hardware/software keys
            VStack(alignment: .leading, spacing: 6) {
                Text("快捷按键")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    ForEach(QuickKey.defaults) { key in
                        Button {
                            viewModel.sendKeyEvent(key)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: key.symbolName)
                                    .font(.caption)
                                Text(key.title)
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!hasOnlineTarget)
                        .help("发送 keyevent \(key.keyCode)")
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
        )
        .onAppear {
            isInputFocused = true
        }
        .onChange(of: viewModel.focusInputTrigger) { _ in
            isInputFocused = true
        }
    }

    private var hasOnlineTarget: Bool {
        if viewModel.sendToAllDevices {
            return !viewModel.onlineDevices.isEmpty
        }
        return viewModel.selectedDevice?.state.isOnline == true
    }

    private var canSend: Bool {
        hasOnlineTarget && !viewModel.inputText.isEmpty && !viewModel.isSending
    }

    @ViewBuilder
    private var targetBadge: some View {
        if viewModel.sendToAllDevices && viewModel.onlineDevices.count > 1 {
            Label("全部在线设备 (\(viewModel.onlineDevices.count))", systemImage: "dot.radiowaves.left.and.right")
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.accentColor.opacity(0.15))
                .foregroundColor(.accentColor)
                .clipShape(Capsule())
        } else if let device = viewModel.selectedDevice {
            HStack(spacing: 5) {
                Circle()
                    .fill(device.state.isOnline ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)
                Text(device.displayTitle)
                    .font(.caption)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.secondary.opacity(0.12))
            .clipShape(Capsule())
        } else {
            Text("未选择设备")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.secondary.opacity(0.1))
                .clipShape(Capsule())
        }
    }
}
