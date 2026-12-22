import SwiftUI

struct HistoryAndSnippetsView: View {
    @ObservedObject var viewModel: ADBViewModel

    enum Tab: String, CaseIterable, Identifiable {
        case history = "最近发送"
        case snippets = "常用文本"
        case logs = "执行日志"
        var id: String { rawValue }
    }

    @State private var selectedTab: Tab = .history
    @State private var showAddSnippet = false
    @State private var newSnippetTitle = ""
    @State private var newSnippetText = ""
    @State private var newSnippetEnter = true

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Picker("", selection: $selectedTab) {
                    ForEach(Tab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 260)

                Spacer()

                switch selectedTab {
                case .history:
                    if !viewModel.history.isEmpty {
                        Button("清空历史") {
                            viewModel.clearHistory()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                case .snippets:
                    Button {
                        showAddSnippet.toggle()
                    } label: {
                        Label("新建常用", systemImage: "plus")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .popover(isPresented: $showAddSnippet, arrowEdge: .bottom) {
                        addSnippetPopover
                    }
                case .logs:
                    if !viewModel.logs.isEmpty {
                        Button("清空日志") {
                            viewModel.clearLogs()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                }
            }

            Group {
                switch selectedTab {
                case .history:
                    historyList
                case .snippets:
                    snippetsList
                case .logs:
                    logsList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
            )
        }
    }

    @ViewBuilder
    private var historyList: some View {
        if viewModel.history.isEmpty {
            emptyState(icon: "clock", text: "暂无发送记录", hint: "发送过的文本会自动保存在这里，点击可一键重发")
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.history, id: \.self) { item in
                        HStack(spacing: 8) {
                            Text(item)
                                .font(.system(size: 13, design: .monospaced))
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    viewModel.sendText(item, pressEnter: viewModel.pressEnterAfterSend)
                                }

                            Button {
                                viewModel.inputText = item
                                viewModel.triggerFocusInput()
                            } label: {
                                Image(systemName: "arrow.up.left.square")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .help("填入输入框")

                            Button {
                                viewModel.addSnippet(title: item, text: item, pressEnter: viewModel.pressEnterAfterSend)
                                viewModel.recordLog(.info, "已收藏到常用文本：\(item)")
                            } label: {
                                Image(systemName: "star")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .help("收藏为常用文本")

                            Button {
                                viewModel.sendText(item, pressEnter: viewModel.pressEnterAfterSend)
                            } label: {
                                Image(systemName: "paperplane")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .help("立即重发")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)

                        Divider().padding(.leading, 12)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var snippetsList: some View {
        if viewModel.snippets.isEmpty {
            emptyState(icon: "star", text: "暂无常用文本", hint: "点击右上角「新建常用」或从发送历史中收藏测试账号、URL 等")
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.snippets) { snippet in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(snippet.title)
                                        .font(.system(size: 13, weight: .medium))
                                        .lineLimit(1)
                                    if snippet.pressEnter {
                                        Text("+ 回车")
                                            .font(.system(size: 10))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Color.accentColor.opacity(0.15))
                                            .foregroundColor(.accentColor)
                                            .clipShape(Capsule())
                                    }
                                }
                                if snippet.title != snippet.text {
                                    Text(snippet.text)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.sendText(snippet.text, pressEnter: snippet.pressEnter)
                            }

                            Button {
                                viewModel.sendText(snippet.text, pressEnter: snippet.pressEnter)
                            } label: {
                                Image(systemName: "paperplane")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .help("发送此常用文本")

                            Button {
                                viewModel.deleteSnippet(snippet)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("删除")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)

                        Divider().padding(.leading, 12)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var logsList: some View {
        if viewModel.logs.isEmpty {
            emptyState(icon: "terminal", text: "暂无执行日志", hint: "设备刷新与文本发送记录将显示在这里")
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.logs) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Text(Self.timeFormatter.string(from: entry.timestamp))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                            Circle()
                                .fill(logColor(entry.level))
                                .frame(width: 6, height: 6)
                                .padding(.top, 5)
                            Text(entry.message)
                                .font(.system(size: 12))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)

                        Divider().padding(.leading, 12)
                    }
                }
            }
        }
    }

    private var addSnippetPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("新建常用文本")
                .font(.headline)

            TextField("名称（可选，如：测试密码）", text: $newSnippetTitle)
                .textFieldStyle(.roundedBorder)

            TextField("发送内容", text: $newSnippetText)
                .textFieldStyle(.roundedBorder)

            Toggle("发送后自动按回车", isOn: $newSnippetEnter)
                .toggleStyle(.checkbox)

            HStack {
                Spacer()
                Button("取消") {
                    showAddSnippet = false
                }
                Button("保存") {
                    viewModel.addSnippet(title: newSnippetTitle, text: newSnippetText, pressEnter: newSnippetEnter)
                    newSnippetTitle = ""
                    newSnippetText = ""
                    newSnippetEnter = true
                    showAddSnippet = false
                }
                .keyboardShortcut(.defaultAction)
                .disabled(newSnippetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 280)
    }

    private func emptyState(icon: String, text: String, hint: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.secondary)
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.secondary)
            Text(hint)
                .font(.caption)
                .foregroundColor(.secondary.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func logColor(_ level: LogEntry.Level) -> Color {
        switch level {
        case .info: return .blue
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}
