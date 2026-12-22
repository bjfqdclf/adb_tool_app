import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: ADBViewModel
    @State private var showSettingsPopover = false

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                DeviceListView(viewModel: viewModel, showSettings: $showSettingsPopover)
                    .frame(minWidth: 210, idealWidth: 235, maxWidth: 300)

                VStack(spacing: 14) {
                    QuickInputView(viewModel: viewModel)
                    HistoryAndSnippetsView(viewModel: viewModel)
                }
                .padding(16)
                .frame(minWidth: 400, maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()
            StatusBarView(viewModel: viewModel, showSettings: $showSettingsPopover)
        }
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                Button {
                    Task { await viewModel.refreshDevices(silent: false) }
                } label: {
                    Label("刷新设备", systemImage: "arrow.clockwise")
                }
                .help("刷新已连接的 ADB 设备 (⌘R)")
                .disabled(viewModel.isRefreshing)

                Button {
                    viewModel.isAlwaysOnTop.toggle()
                } label: {
                    Label(
                        viewModel.isAlwaysOnTop ? "取消置顶" : "窗口置顶",
                        systemImage: viewModel.isAlwaysOnTop ? "pin.fill" : "pin"
                    )
                }
                .help("窗口置顶，方便边看模拟器/手机边输入 (⌘T)")

                Button {
                    showSettingsPopover.toggle()
                } label: {
                    Label("设置", systemImage: "gearshape")
                }
                .help("ADB 路径与偏好设置")
                .popover(isPresented: $showSettingsPopover, arrowEdge: .bottom) {
                    SettingsPopoverView(viewModel: viewModel)
                }
            }
        }
    }
}

private struct StatusBarView: View {
    @ObservedObject var viewModel: ADBViewModel
    @Binding var showSettings: Bool

    var body: some View {
        HStack(spacing: 8) {
            if let banner = viewModel.statusBanner {
                Image(systemName: iconName(for: banner.level))
                    .foregroundColor(color(for: banner.level))
                    .font(.caption)
                Text(banner.message)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else {
                Image(systemName: "checkmark.circle")
                    .foregroundColor(.secondary)
                    .font(.caption)
                Text("就绪 — 选择设备后输入文本并按回车发送")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                showSettings = true
            } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.resolvedADBPath != nil ? Color.green : Color.red)
                        .frame(width: 7, height: 7)
                    Text(viewModel.resolvedADBPath != nil ? "ADB 已就绪" : "未找到 ADB")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .buttonStyle(.plain)
            .help(viewModel.resolvedADBPath ?? "点击配置 ADB 路径")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func iconName(for level: LogEntry.Level) -> String {
        switch level {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    private func color(for level: LogEntry.Level) -> Color {
        switch level {
        case .info: return .blue
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}
