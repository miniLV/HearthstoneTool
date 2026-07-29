import SwiftUI

struct NativeReconnectSettingsView: View {
    @ObservedObject var reconnectManager: NativeReconnectManager
    @AppStorage(PanelPreference.floatingDefaultsKey) private var isFloatingPanel = true
    @State private var shortcut = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("设置与诊断")
                        .font(.title2.weight(.bold))
                    Text("本工具只在完整验证一条当前炉石连接后请求重连；无法确认时不会猜测或断开其他流量。")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                GroupBox("原生连接扩展") {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(reconnectManager.lastStatus, systemImage: reconnectManager.state.symbol)
                            .foregroundStyle(reconnectManager.state.tint)
                        Text("首次使用需要在系统提示中批准网络扩展。它不依赖其他代理应用或本地 HTTP API。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("刷新扩展状态") { reconnectManager.refresh() }
                            .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                }

                GroupBox("触发方式") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("仅手动触发。面板按钮与全局快捷键都会走同一条安全核验流程；注册冲突时不会接管快捷键。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("快捷键显示", text: $shortcut)
                            .textFieldStyle(.roundedBorder)
                        Button("保存快捷键显示") { reconnectManager.saveShortcut(shortcut) }
                            .buttonStyle(.bordered)
                        Text(reconnectManager.hotkeyReady ? "已注册" : "未注册")
                            .font(.caption)
                            .foregroundStyle(reconnectManager.hotkeyReady ? .green : .orange)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                }

                GroupBox("面板行为") {
                    Toggle("浮动显示在其他窗口上方", isOn: $isFloatingPanel)
                        .onChange(of: isFloatingPanel) { _, _ in
                            NotificationCenter.default.post(name: PanelPreference.changedNotification, object: nil)
                        }
                    Text("默认开启。关闭后更容易截图、录屏或分享。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                GroupBox("安全边界") {
                    Text("不会自动判断战斗、不会收集胜率或截图，也不会以端口、进程名、最新地址或多条候选作为回退条件。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(22)
        }
        .frame(minWidth: 560, minHeight: 570)
        .onAppear { shortcut = reconnectManager.shortcutDescription }
        .background(.regularMaterial)
    }
}

extension NativeReconnectManager.State {
    var tint: Color {
        switch self {
        case .ready, .reconnectRequested: .green
        case .safeRefusal, .failed, .needsSetup: .orange
        default: .secondary
        }
    }
}
