import AppKit
import SwiftUI

struct DeviceListView: View {
    @ObservedObject var viewModel: ADBViewModel
    @Binding var showSettings: Bool

    @State private var showWifiPopover = false
    @State private var wifiAddress = ""
    @State private var isConnectingWifi = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("连接设备")
                    .font(.headline)
                if !viewModel.onlineDevices.isEmpty {
                    Text("\(viewModel.onlineDevices.count)")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.18))
                        .foregroundColor(.accentColor)
                        .clipShape(Capsule())
                }
                Spacer()

                Button {
                    showWifiPopover.toggle()
                } label: {
                    Image(systemName: "wifi.badge.plus")
                        .font(.system(size: 13))
                }
                .buttonStyle(.borderless)
                .help("连接无线 ADB 设备 (ip:port)")
                .popover(isPresented: $showWifiPopover, arrowEdge: .bottom) {
                    wifiConnectPopover
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            // Body
            if viewModel.resolvedADBPath == nil {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 28))
                        .foregroundColor(.orange)
                    Text("未检测到 adb")
                        .font(.subheadline.weight(.medium))
                    Text("请安装 Android Platform-Tools 或在设置中指定 adb 路径")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                    Button("配置 ADB 路径") {
                        showSettings = true
                    }
                    .controlSize(.small)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.devices.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "iphone.slash")
                        .font(.system(size: 28))
                        .foregroundColor(.secondary)
                    Text("无设备连接")
                        .font(.subheadline.weight(.medium))
                    Text("请通过 USB 连接并开启调试模式，或点击右上角连接无线 ADB")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                    Button("手动刷新") {
                        Task { await viewModel.refreshDevices(silent: false) }
                    }
                    .controlSize(.small)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $viewModel.selectedDeviceId) {
                    ForEach(viewModel.devices) { device in
                        DeviceRow(device: device)
                            .tag(device.id)
                            .contextMenu {
                                Button("复制设备序列号") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(device.id, forType: .string)
                                }
                                if device.connectionType == .wifi {
                                    Divider()
                                    Button("断开无线连接") {
                                        viewModel.disconnectWireless(deviceId: device.id)
                                    }
                                }
                            }
                    }
                }
                .listStyle(.sidebar)
            }

            // Broadcast footer when multiple online devices exist
            if viewModel.onlineDevices.count > 1 {
                Divider()
                Toggle(isOn: $viewModel.sendToAllDevices) {
                    Text("广播到全部在线设备 (\(viewModel.onlineDevices.count))")
                        .font(.caption)
                }
                .toggleStyle(.checkbox)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.4))
    }

    private var wifiConnectPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("无线 ADB 连接")
                .font(.headline)
            Text("输入设备的 IP 和端口（例如 192.168.1.100:5555）")
                .font(.caption)
                .foregroundColor(.secondary)

            TextField("192.168.1.100:5555", text: $wifiAddress)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    performWifiConnect()
                }

            HStack {
                Spacer()
                Button("取消") {
                    showWifiPopover = false
                }
                Button(isConnectingWifi ? "连接中..." : "连接") {
                    performWifiConnect()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(wifiAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isConnectingWifi)
            }
        }
        .padding(14)
        .frame(width: 280)
    }

    private func performWifiConnect() {
        let addr = wifiAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !addr.isEmpty else { return }
        isConnectingWifi = true
        Task {
            let ok = await viewModel.connectWireless(address: addr)
            isConnectingWifi = false
            if ok {
                wifiAddress = ""
                showWifiPopover = false
            }
        }
    }
}

private struct DeviceRow: View {
    let device: ADBDevice

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: device.connectionType.symbolName)
                .font(.system(size: 15))
                .foregroundColor(device.state.isOnline ? .accentColor : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(device.displayTitle)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    statusBadge
                }

                Text(device.id)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.vertical, 3)
    }

    private var statusBadge: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)
            Text(device.state.displayName)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(statusColor)
        }
    }

    private var statusColor: Color {
        switch device.state {
        case .device: return .green
        case .unauthorized: return .orange
        case .offline, .unknown: return .secondary
        }
    }
}
