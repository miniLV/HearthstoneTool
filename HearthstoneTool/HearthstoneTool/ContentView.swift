import SwiftUI
import AppKit

struct ContentView: View {
    private let showSettings: () -> Void
    @StateObject private var networkManager = NetworkManager.shared

    init(showSettings: @escaping () -> Void = {}) {
        self.showSettings = showSettings
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("炉石战斗跳过工具")
                    .font(.headline)
                    .fontWeight(.medium)

                Spacer()

                Circle()
                    .fill(networkManager.hearthstoneRunning ? Color.green : Color.red)
                    .frame(width: 8, height: 8)
                    .help(networkManager.hearthstoneRunning ? "炉石传说正在运行" : "未检测到炉石传说")

                Button("⚙️") {
                    showSettings()
                }
                .buttonStyle(.borderless)
                .foregroundColor(networkManager.controllerReady ? .green : .orange)
                .help("控制器与快捷键设置")
            }

            Button {
                networkManager.skipCombat()
            } label: {
                HStack(spacing: 8) {
                    if networkManager.isBusy {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(networkManager.primaryActionTitle)
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(networkManager.isBusy ? Color.gray : Color.red)
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .disabled(networkManager.isBusy)

            if !networkManager.lastActionStatus.isEmpty {
                Text(networkManager.lastActionStatus)
                    .font(.caption)
                    .foregroundColor(networkManager.actionState == .failed ? .red : .blue)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .task {
            while !Task.isCancelled {
                networkManager.checkHearthstoneStatus()
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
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
            VStack(spacing: 18) {
                HStack {
                    Text("本地控制器设置")
                        .font(.headline)
                    Spacer()
                    Button("保存") {
                        saveControllerSettings()
                    }
                }

                if !networkManager.lastActionStatus.isEmpty {
                    Text(networkManager.lastActionStatus)
                        .font(.caption)
                        .foregroundColor(networkManager.actionState == .failed ? .red : .blue)
                        .multilineTextAlignment(.center)
                }

                controllerSection
                panelSection
                shortcutSection
                DebugConsoleView()
                riskSection

                Button("退出应用") {
                    NSApplication.shared.terminate(nil)
                }
                .foregroundColor(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.08))
                .cornerRadius(8)
            }
            .padding(20)
        }
        .frame(minWidth: 520, maxWidth: 520, minHeight: 600)
        .onAppear {
            endpoint = networkManager.controllerEndpoint
            secret = networkManager.getControllerSecret() ?? ""
            shortcut = networkManager.shortcutKey
        }
    }

    private var controllerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Clash-compatible Controller")
                .font(.subheadline)
                .fontWeight(.semibold)

            TextField("例如 http://127.0.0.1:53378", text: $endpoint)
                .textFieldStyle(.roundedBorder)

            HStack {
                Group {
                    if showSecret {
                        TextField("可选的 controller secret", text: $secret)
                    } else {
                        SecureField("可选的 controller secret", text: $secret)
                    }
                }
                .textFieldStyle(.roundedBorder)

                Button {
                    showSecret.toggle()
                } label: {
                    Image(systemName: showSecret ? "eye.slash" : "eye")
                }
                .buttonStyle(.borderless)
            }

            HStack {
                Button("保存设置") {
                    saveControllerSettings()
                }

                Button("测试控制器") {
                    guard saveControllerSettings() else { return }
                    networkManager.testController()
                }
                .disabled(networkManager.isBusy)

                Button("检查游戏服连接") {
                    guard saveControllerSettings() else { return }
                    networkManager.inspectHearthstoneConnections()
                }
                .disabled(networkManager.isBusy)

                if networkManager.hasControllerSecret {
                    Button("清除密钥") {
                        networkManager.clearControllerSecret()
                        secret = ""
                    }
                    .foregroundColor(.red)
                }
            }

            Text("仅允许带端口的本机地址（127.0.0.1、localhost 或 ::1）；可省略 http://。应用不会安装或下载代理核心。")
                .font(.caption)
                .foregroundColor(.secondary)

            Text("前置条件：可信的 Clash-compatible 核心已开启 TUN、external-controller、secret，并设置 find-process-mode: always。工具还会读取本次炉石启动生成的 GameNetLogger.log，只用其中的游戏服 IP 与端口核对连接；日志缺失或无法证明属于本次启动时会安全拒绝操作。")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("全局快捷键")
                .font(.subheadline)
                .fontWeight(.semibold)

            HStack {
                TextField("例如 CMD+R", text: $shortcut)
                    .textFieldStyle(.roundedBorder)
                Button("设置") {
                    networkManager.setShortcutKey(shortcut.uppercased())
                }
                .disabled(shortcut.isEmpty)
            }

            Text("当前：\(networkManager.shortcutKey)；\(networkManager.hotKeyReady ? "已注册" : "未注册/有冲突")。支持 CMD、CTRL、OPT、SHIFT、F1–F12 与方向键。")
                .font(.caption)
                .foregroundColor(networkManager.hotKeyReady ? .secondary : .red)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var panelSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("保持主面板悬浮在最前", isOn: $isFloatingPanel)
                .onChange(of: isFloatingPanel) { _, _ in
                    NotificationCenter.default.post(name: PanelPreference.changedNotification, object: nil)
                }
            Text("默认开启。关闭后主面板会成为普通窗口，便于截图。")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var riskSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("使用边界")
                .font(.subheadline)
                .fontWeight(.semibold)
            Text("按钮只会在两次本场游戏服日志证据和两次 controller 快照都稳定、且都唯一指向同一条炉石 TCP 连接时发送一次关闭请求；无法确认时会拒绝操作，不会退化成全局断网。")
            Text("应用只读取游戏服端点，不读取或推断炉石的战斗阶段；是否处于目标战斗阶段仍由你在按键前确认。")
            Text("主动重连可能违反 Blizzard 服务条款并带来账号风险。请勿在天梯、赛事或不知情玩家参与的公开对局中测试。")
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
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
