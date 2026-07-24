import SwiftUI
import AppKit

struct ContentView: View {
    private let showSettings: () -> Void
    @StateObject private var networkManager = NetworkManager.shared

    init(showSettings: @escaping () -> Void = {}) {
        self.showSettings = showSettings
    }

    var body: some View {
        VStack(spacing: 14) {
            header
            primaryAction
            statusBanner
        }
        .padding(16)
        .frame(width: 440)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.12))
        }
        .padding(2)
        .task {
            while !Task.isCancelled {
                networkManager.checkHearthstoneStatus()
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "bolt.shield.fill")
                .font(.title3)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 2) {
                Text("炉石战斗跳过工具")
                    .font(.headline)
                Text("只关闭经过验证的单条游戏服连接")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)
            readinessBadge

            Button(action: showSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
            .help("打开控制器、快捷键与面板设置")
            .accessibilityLabel("打开设置")
        }
    }

    private var primaryAction: some View {
        Button {
            networkManager.skipCombat()
        } label: {
            HStack(spacing: 12) {
                Group {
                    if networkManager.isBusy {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "forward.fill")
                    }
                }
                .frame(width: 18)

                VStack(alignment: .leading, spacing: 2) {
                    Text(networkManager.primaryActionTitle)
                        .font(.headline)
                    Text(networkManager.isBusy ? "正在核对本次游戏服连接" : "仅在你确认战斗时手动触发")
                        .font(.caption)
                        .opacity(0.85)
                }

                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(actionBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(networkManager.isBusy)
        .opacity(networkManager.isBusy ? 0.72 : 1)
    }

    private var readinessBadge: some View {
        Label(readiness.text, systemImage: readiness.symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(readiness.tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(readiness.tint.opacity(0.14), in: Capsule())
    }

    private var statusBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: statusSymbol)
                .foregroundStyle(statusTint)
            Text(statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(statusTint.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var readiness: (text: String, symbol: String, tint: Color) {
        if !networkManager.hearthstoneRunning {
            return ("等待炉石", "circle.dotted", .secondary)
        }
        if networkManager.controllerReady {
            return ("已就绪", "checkmark.circle.fill", .green)
        }
        return ("待验证", "exclamationmark.circle.fill", .orange)
    }

    private var statusMessage: String {
        networkManager.lastActionStatus.isEmpty ? "先打开设置，测试本机 Controller 后再使用主按钮。" : networkManager.lastActionStatus
    }

    private var statusTint: Color {
        networkManager.actionState == .failed ? .red : (networkManager.controllerReady ? .green : .orange)
    }

    private var statusSymbol: String {
        networkManager.actionState == .failed ? "exclamationmark.triangle.fill" : (networkManager.controllerReady ? "checkmark.circle.fill" : "info.circle.fill")
    }

    private var actionBackground: LinearGradient {
        LinearGradient(
            colors: networkManager.isBusy ? [.gray, .gray.opacity(0.8)] : [.red, .orange],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct ControllerSettingsView: View {
    @ObservedObject var networkManager: NetworkManager

    @State private var endpoint = ""
    @State private var secret = ""
    @State private var showSecret = false
    @State private var shortcut = ""
    @AppStorage(PanelPreference.floatingDefaultsKey) private var isFloatingPanel = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                settingsHeader

                if !networkManager.lastActionStatus.isEmpty {
                    settingsStatus
                }

                GroupBox {
                    controllerSection
                } label: {
                    Label("本地 Controller", systemImage: "shield.lefthalf.filled")
                }

                GroupBox {
                    panelSection
                } label: {
                    Label("面板行为", systemImage: "macwindow")
                }

                GroupBox {
                    shortcutSection
                } label: {
                    Label("全局快捷键", systemImage: "command")
                }

                GroupBox {
                    DebugConsoleView()
                } label: {
                    Label("诊断", systemImage: "ladybug")
                }

                riskSection

                Button("退出应用", role: .destructive) {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(20)
        }
        .background(.regularMaterial)
        .frame(minWidth: 540, maxWidth: 540, minHeight: 650)
        .onAppear {
            endpoint = networkManager.controllerEndpoint
            secret = networkManager.getControllerSecret() ?? ""
            shortcut = networkManager.shortcutKey
        }
    }

    private var settingsHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("本地控制器设置")
                .font(.title3.weight(.semibold))
            Text("密钥只保存在本机钥匙串；所有 Controller 请求仅发送到 loopback 地址。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var settingsStatus: some View {
        Label(networkManager.lastActionStatus, systemImage: networkManager.actionState == .failed ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
            .font(.caption)
            .foregroundStyle(networkManager.actionState == .failed ? .red : .green)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((networkManager.actionState == .failed ? Color.red : Color.green).opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var controllerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("地址")
                .font(.caption.weight(.medium))
            TextField("例如 127.0.0.1:53378", text: $endpoint)
                .textFieldStyle(.roundedBorder)

            Text("Controller secret（配置了就必填）")
                .font(.caption.weight(.medium))
            HStack {
                Group {
                    if showSecret {
                        TextField("本地 Controller 密钥", text: $secret)
                    } else {
                        SecureField("本地 Controller 密钥", text: $secret)
                    }
                }
                .textFieldStyle(.roundedBorder)

                Button {
                    showSecret.toggle()
                } label: {
                    Image(systemName: showSecret ? "eye.slash" : "eye")
                }
                .buttonStyle(.bordered)
                .help(showSecret ? "隐藏密钥" : "显示密钥")
            }

            HStack {
                Button("保存") {
                    saveControllerSettings()
                }
                .buttonStyle(.bordered)

                Button("测试 Controller") {
                    guard saveControllerSettings() else { return }
                    networkManager.testController()
                }
                .buttonStyle(.borderedProminent)
                .disabled(networkManager.isBusy)

                Button("检查游戏服") {
                    guard saveControllerSettings() else { return }
                    networkManager.inspectHearthstoneConnections()
                }
                .buttonStyle(.bordered)
                .disabled(networkManager.isBusy)

                Spacer(minLength: 0)

                if networkManager.hasControllerSecret {
                    Button("清除密钥", role: .destructive) {
                        networkManager.clearControllerSecret()
                        secret = ""
                    }
                    .buttonStyle(.bordered)
                }
            }

            Text("仅允许带端口的 127.0.0.1、localhost 或 ::1；可省略 http://。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    private var panelSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("保持主面板悬浮在最前", isOn: $isFloatingPanel)
                .onChange(of: isFloatingPanel) { _, _ in
                    NotificationCenter.default.post(name: PanelPreference.changedNotification, object: nil)
                }
            Text("默认开启。关闭后主面板成为普通窗口，更容易截图和录屏。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("例如 CMD+R", text: $shortcut)
                    .textFieldStyle(.roundedBorder)
                Button("应用") {
                    networkManager.setShortcutKey(shortcut.uppercased())
                }
                .buttonStyle(.bordered)
                .disabled(shortcut.isEmpty)
            }

            Text("当前：\(networkManager.shortcutKey)；\(networkManager.hotKeyReady ? "已注册" : "未注册或冲突")。支持 CMD、CTRL、OPT、SHIFT、F1–F12 与方向键。")
                .font(.caption)
                .foregroundStyle(networkManager.hotKeyReady ? Color.secondary : Color.red)
        }
        .padding(.top, 4)
    }

    private var riskSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("使用边界", systemImage: "exclamationmark.shield.fill")
                .font(.subheadline.weight(.semibold))
            Text("按钮只会在两次本场游戏服日志证据和两次 Controller 快照都稳定、且唯一指向同一条炉石 TCP 连接时发送一次关闭请求。无法确认时会拒绝操作，不会退化成全局断网。")
            Text("是否处于目标战斗阶段仍由你在按键前确认。主动重连可能违反 Blizzard 服务条款；请勿在天梯、赛事或不知情玩家参与的公开对局中测试。")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(12)
        .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @discardableResult
    private func saveControllerSettings() -> Bool {
        let saved = networkManager.saveControllerSettings(endpoint: endpoint, secret: secret)
        if saved {
            endpoint = networkManager.controllerEndpoint
        }
        return saved
    }
}

#Preview {
    ContentView()
}
