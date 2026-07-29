import AppKit
import Combine
import Foundation
import NetworkExtension

@MainActor
final class NativeReconnectManager: ObservableObject {
    static let shared = NativeReconnectManager()

    enum State: Equatable {
        case waitingForGame
        case needsSetup
        case validating
        case ready
        case reconnectRequested
        case safeRefusal(String)
        case failed(String)
    }

    @Published private(set) var state: State = .needsSetup
    @Published private(set) var hearthstoneRunning = false
    @Published private(set) var extensionInstalled = false
    @Published private(set) var lastStatus = "尚未完成原生连接扩展验证。"
    @Published private(set) var hotkeyReady = false
    @Published var shortcutDescription: String

    private static let shortcutDefaultsKey = "nativeReconnectShortcut"
    private static let hearthstoneExecutableSuffix = "/Hearthstone.app/Contents/MacOS/Hearthstone"
    private lazy var hotkey = NativeReconnectHotkey { [weak self] in
        Task { @MainActor [weak self] in self?.requestReconnect() }
    }

    private init() {
        shortcutDescription = UserDefaults.standard.string(forKey: Self.shortcutDefaultsKey) ?? "CMD+SHIFT+R"
        hotkeyReady = hotkey.register(shortcut: shortcutDescription)
        refresh()
    }

    func refresh() {
        hearthstoneRunning = NSWorkspace.shared.runningApplications.contains { app in
            guard let url = app.executableURL?.path else { return false }
            return url.hasSuffix(Self.hearthstoneExecutableSuffix)
        }

        Task { await loadExtensionState() }
    }

    func requestReconnect() {
        refresh()
        guard hearthstoneRunning else {
            state = .waitingForGame
            lastStatus = "未检测到正在运行的炉石。启动游戏并进入战斗后再手动请求重连。"
            return
        }

        guard extensionInstalled else {
            state = .needsSetup
            lastStatus = "原生连接扩展尚未获系统批准；为避免误断连接，已安全拒绝。"
            return
        }

        // The extension must prove a current-session endpoint, Hearthstone
        // signing identity and exactly one relaying flow before this app can
        // publish a mailbox command. Until Phase 0 captures that proof on a
        // real device, the only correct action is a safe refusal.
        state = .safeRefusal("尚未收到可唯一验证的炉石连接")
        lastStatus = "没有可唯一验证的当前游戏服连接；未断开任何网络。"
    }

    func saveShortcut(_ value: String) {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard hotkey.register(shortcut: normalized) else {
            hotkeyReady = false
            lastStatus = "无法注册快捷键，可能格式错误或与其他应用冲突。"
            return
        }
        shortcutDescription = normalized
        UserDefaults.standard.set(normalized, forKey: Self.shortcutDefaultsKey)
        hotkeyReady = true
        lastStatus = "全局快捷键已注册为 \(normalized)。"
    }

    private func loadExtensionState() async {
        state = hearthstoneRunning ? .validating : .waitingForGame
        do {
            let managers = try await NETransparentProxyManager.loadAllFromPreferences()
            extensionInstalled = managers.contains { $0.isEnabled }
            if extensionInstalled {
                state = hearthstoneRunning ? .ready : .waitingForGame
                lastStatus = hearthstoneRunning
                    ? "原生扩展已获批准；正在等待当前游戏服的完整验证证据。"
                    : "原生扩展已获批准，等待炉石启动。"
            } else {
                state = .needsSetup
                lastStatus = "请在设置中安装并批准原生连接扩展。"
            }
        } catch {
            extensionInstalled = false
            state = .needsSetup
            lastStatus = "无法读取原生扩展状态：\(error.localizedDescription)"
        }
    }
}

extension NativeReconnectManager.State {
    var title: String {
        switch self {
        case .waitingForGame: return "等待炉石"
        case .needsSetup: return "需要设置"
        case .validating: return "正在核验"
        case .ready: return "已就绪"
        case .reconnectRequested: return "已请求重连"
        case .safeRefusal: return "安全拒绝"
        case .failed: return "需要处理"
        }
    }

    var symbol: String {
        switch self {
        case .waitingForGame: return "circle.dotted"
        case .needsSetup: return "shield.lefthalf.filled"
        case .validating: return "waveform.path.ecg"
        case .ready, .reconnectRequested: return "checkmark.circle.fill"
        case .safeRefusal, .failed: return "exclamationmark.triangle.fill"
        }
    }
}
