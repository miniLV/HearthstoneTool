import Foundation
import AppKit
import Combine
import Security
import Carbon

@MainActor
final class NetworkManager: ObservableObject {
    static let shared = NetworkManager()

    enum ActionState: Equatable {
        case ready
        case observing
        case closing
        case requestAccepted
        case failed
    }

    @Published private(set) var actionState: ActionState = .ready
    @Published private(set) var isBusy = false
    @Published private(set) var hearthstoneRunning = false
    @Published private(set) var controllerReady = false
    @Published private(set) var hotKeyReady = false
    @Published private(set) var hasControllerSecret = false
    @Published private(set) var lastActionStatus = ""
    @Published var controllerEndpoint: String
    @Published var shortcutKey: String

    var primaryActionTitle: String {
        switch actionState {
        case .observing: return "正在识别战斗连接…"
        case .closing: return "正在关闭战斗连接…"
        default: return "跳过战斗动画"
        }
    }

    private static let defaultEndpoint = "http://127.0.0.1:9090"
    private static let endpointDefaultsKey = "controllerEndpoint"
    private static let shortcutDefaultsKey = "shortcutKey"
    private static let controllerSecretAccount = "controllerSecret"
    private static let hearthstoneExecutableSuffix = "/Hearthstone.app/Contents/MacOS/Hearthstone"

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var lastCloseTime: Date?

    private struct HearthstoneSession {
        let launchDate: Date
        let logsRootURL: URL
    }

    init() {
        controllerEndpoint = UserDefaults.standard.string(forKey: Self.endpointDefaultsKey) ?? Self.defaultEndpoint
        shortcutKey = UserDefaults.standard.string(forKey: Self.shortcutDefaultsKey) ?? "CMD+R"
        hasControllerSecret = loadControllerSecret() != nil
        checkHearthstoneStatus()
        hotKeyReady = setupGlobalHotkey()
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    // MARK: - Public actions

    func checkHearthstoneStatus() {
        hearthstoneRunning = !runningHearthstoneApplications().isEmpty
    }

    @discardableResult
    func saveControllerSettings(endpoint rawEndpoint: String, secret: String) -> Bool {
        do {
            let endpoint = try ControllerEndpoint(rawValue: rawEndpoint.trimmingCharacters(in: .whitespacesAndNewlines))
            guard saveControllerSecret(secret) else {
                fail("无法将 controller secret 保存到钥匙串")
                return false
            }

            controllerEndpoint = endpoint.baseURL.absoluteString
            UserDefaults.standard.set(controllerEndpoint, forKey: Self.endpointDefaultsKey)
            hasControllerSecret = !secret.isEmpty
            controllerReady = false
            actionState = .ready
            lastActionStatus = "本地控制器设置已保存"
            DebugLogger.shared.log("控制器地址已保存: \(controllerEndpoint)")
            return true
        } catch {
            fail("控制器地址无效：仅支持带端口的本机 HTTP 地址")
            return false
        }
    }

    func getControllerSecret() -> String? {
        loadControllerSecret()
    }

    func clearControllerSecret() {
        deleteControllerSecret()
        hasControllerSecret = false
        controllerReady = false
        lastActionStatus = "controller secret 已清除"
    }

    func testController() {
        guard beginOperation(state: .observing, status: "正在测试本地控制器…") else { return }

        Task {
            defer { isBusy = false }
            do {
                let client = try makeClient()
                let version = try await client.validateVersion()
                let connections = try await client.fetchConnections()
                let processPathCount = connections.filter {
                    $0.metadata.processPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                }.count
                controllerReady = true
                actionState = .ready
                lastActionStatus = "控制器可读（\(version)，\(connections.count) 条连接）"
                DebugLogger.shared.log("控制器连接成功，版本: \(version)，连接: \(connections.count)，带进程路径: \(processPathCount)")
            } catch {
                controllerReady = false
                fail("控制器测试失败：\(describe(error))")
            }
        }
    }

    func inspectHearthstoneConnections() {
        checkHearthstoneStatus()
        let session: HearthstoneSession
        do { session = try currentHearthstoneSession() }
        catch { fail(describe(error)); return }
        guard beginOperation(state: .observing, status: "正在检查炉石连接…") else { return }

        Task {
            defer { isBusy = false }
            do {
                let client = try makeClient()
                let version = try await client.validateVersion()
                controllerReady = true
                let evidence = try GameServerEndpointResolver(logsRootURL: session.logsRootURL)
                    .resolve(processLaunchDate: session.launchDate)
                let connections = try await client.fetchConnections()
                logHearthstoneConnections(connections)
                let selected = try ConnectionSelector.selectHearthstoneGameConnection(
                    from: connections,
                    matching: evidence.endpoint
                )
                actionState = .ready
                lastActionStatus = "找到唯一游戏服候选：\(selected.destinationEndpoint.redactedDescription)"
                DebugLogger.shared.log("本次启动的游戏服日志证据已与唯一 controller 连接匹配（\(selected.destinationEndpoint.redactedDescription)）")
                DebugLogger.shared.log("控制器版本: \(version)")
            } catch {
                fail("游戏服连接检查失败：\(describe(error))")
            }
        }
    }

    func skipCombat() {
        checkHearthstoneStatus()
        let session: HearthstoneSession
        do { session = try currentHearthstoneSession() }
        catch { fail(describe(error)); return }
        if let lastCloseTime, Date().timeIntervalSince(lastCloseTime) < 1.5 {
            fail("操作过于频繁，请稍后再试")
            return
        }
        guard beginOperation(state: .observing, status: "正在识别战斗连接…") else { return }

        Task {
            defer { isBusy = false }
            do {
                let client = try makeClient()
                _ = try await client.validateVersion()
                controllerReady = true

                let resolver = GameServerEndpointResolver(logsRootURL: session.logsRootURL)
                let firstEvidence = try resolver.resolve(processLaunchDate: session.launchDate)
                let firstSnapshot = try await client.fetchConnections()
                logHearthstoneConnections(firstSnapshot)
                let firstSelection = try ConnectionSelector.selectHearthstoneGameConnection(
                    from: firstSnapshot,
                    matching: firstEvidence.endpoint
                )

                let secondEvidence = try resolver.resolve(processLaunchDate: session.launchDate)
                let secondSnapshot = try await client.fetchConnections()
                let secondSelection = try ConnectionSelector.selectHearthstoneGameConnection(
                    from: secondSnapshot,
                    matching: secondEvidence.endpoint
                )
                guard firstEvidence == secondEvidence else {
                    throw LocalActionError.evidenceChanged
                }
                guard firstSelection.connection.id == secondSelection.connection.id,
                      firstSelection.destinationEndpoint == secondSelection.destinationEndpoint,
                      firstSelection.identity == secondSelection.identity
                else {
                    throw LocalActionError.targetChanged
                }

                actionState = .closing
                lastActionStatus = "已确认唯一游戏服连接，正在关闭…"
                try await client.closeConnection(id: firstSelection.connection.id)
                lastCloseTime = Date()

                let finalSnapshot = try await client.fetchConnections()
                guard !finalSnapshot.contains(where: { $0.id == firstSelection.connection.id }) else {
                    throw LocalActionError.closeNotConfirmed
                }

                actionState = .requestAccepted
                lastActionStatus = "controller 已不再报告该游戏服连接；请观察炉石重连"
                DebugLogger.shared.log("controller 已不再报告所选游戏服连接；客户端重连与动画跳过状态尚未确认")
            } catch {
                fail("未执行或未确认跳过：\(describe(error))")
            }
        }
    }

    // MARK: - Controller

    private func makeClient() throws -> ClashControllerClient {
        let endpoint = try ControllerEndpoint(rawValue: controllerEndpoint)
        let secret = loadControllerSecret()
        return ClashControllerClient(configuration: ControllerConfiguration(endpoint: endpoint, secret: secret))
    }

    private func runningHearthstoneApplications() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.executableURL?.path.hasSuffix(Self.hearthstoneExecutableSuffix) == true
        }
    }

    private func currentHearthstoneSession() throws -> HearthstoneSession {
        let applications = runningHearthstoneApplications()
        guard !applications.isEmpty else { throw LocalActionError.hearthstoneNotRunning }
        guard applications.count == 1 else { throw LocalActionError.hearthstoneProcessAmbiguous }
        guard let launchDate = applications[0].launchDate,
              let bundleURL = applications[0].bundleURL
        else { throw LocalActionError.missingHearthstoneLaunchMetadata }

        return HearthstoneSession(
            launchDate: launchDate,
            logsRootURL: bundleURL.deletingLastPathComponent().appendingPathComponent("Logs", isDirectory: true)
        )
    }

    private func logHearthstoneConnections(_ connections: [ClashConnection]) {
        let hearthstoneConnections = connections.filter(\.isHearthstoneProcess)
        if hearthstoneConnections.isEmpty {
            DebugLogger.shared.log("controller 快照中没有带炉石进程信息的连接；请确认 TUN 与 find-process-mode: always")
            return
        }

        DebugLogger.shared.log("发现 \(hearthstoneConnections.count) 条炉石连接：")
        for connection in hearthstoneConnections {
            DebugLogger.shared.log(connection.diagnosticSummary)
        }
    }

    private func beginOperation(state: ActionState, status: String) -> Bool {
        guard !isBusy else {
            lastActionStatus = "已有操作正在进行"
            return false
        }
        isBusy = true
        actionState = state
        lastActionStatus = status
        return true
    }

    private func fail(_ message: String) {
        actionState = .failed
        lastActionStatus = message
        DebugLogger.shared.log(message)
    }

    private func describe(_ error: Error) -> String {
        if let error = error as? ControllerError { return error.description }
        if let error = error as? ConnectionSelectorError { return error.description }
        if let error = error as? GameServerEndpointResolverError { return error.description }
        if let error = error as? LocalActionError { return error.errorDescription }
        return error.localizedDescription
    }

    private enum LocalActionError: Error {
        case hearthstoneNotRunning
        case hearthstoneProcessAmbiguous
        case missingHearthstoneLaunchMetadata
        case evidenceChanged
        case targetChanged
        case closeNotConfirmed

        var errorDescription: String {
            switch self {
            case .hearthstoneNotRunning: return "请先启动炉石传说"
            case .hearthstoneProcessAmbiguous: return "检测到多个炉石进程，已安全取消"
            case .missingHearthstoneLaunchMetadata: return "无法确认炉石本次启动信息，已安全取消"
            case .evidenceChanged: return "两次游戏服日志证据不一致，已安全取消"
            case .targetChanged: return "两次快照的游戏服连接身份不一致，已安全取消"
            case .closeNotConfirmed: return "controller 已接受请求，但目标连接仍存在"
            }
        }
    }

    // MARK: - Keychain

    private var keychainService: String {
        Bundle.main.bundleIdentifier ?? "com.HearthstoneTool.HearthstoneTool"
    }

    private func saveControllerSecret(_ secret: String) -> Bool {
        guard !secret.isEmpty else {
            deleteControllerSecret()
            return true
        }
        guard let data = secret.data(using: .utf8) else { return false }

        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: Self.controllerSecretAccount
        ]
        let update = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(identity as CFDictionary, update as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        guard updateStatus == errSecItemNotFound else { return false }

        var newItem = identity
        newItem[kSecValueData as String] = data
        newItem[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(newItem as CFDictionary, nil) == errSecSuccess
    }

    private func loadControllerSecret() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: Self.controllerSecretAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func deleteControllerSecret() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: Self.controllerSecretAccount
        ]
        SecItemDelete(query as CFDictionary)
    }

    // MARK: - Global hotkey

    func setShortcutKey(_ shortcut: String) {
        let normalizedShortcut = shortcut.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard parseShortcutKey(normalizedShortcut) != nil else {
            fail("无法识别快捷键：\(shortcut)")
            return
        }

        let previousShortcut = shortcutKey
        unregisterGlobalHotkey()
        shortcutKey = normalizedShortcut
        if setupGlobalHotkey() {
            hotKeyReady = true
            UserDefaults.standard.set(normalizedShortcut, forKey: Self.shortcutDefaultsKey)
            actionState = .ready
            lastActionStatus = "快捷键已注册为 \(normalizedShortcut)"
            return
        }

        shortcutKey = previousShortcut
        hotKeyReady = setupGlobalHotkey()
        let recovery = hotKeyReady ? "已恢复 \(previousShortcut)" : "原快捷键也未能恢复"
        fail("快捷键注册失败，可能与其他应用冲突；\(recovery)")
    }

    private func setupGlobalHotkey() -> Bool {
        guard let (keyCode, modifiers) = parseShortcutKey(shortcutKey) else { return false }

        let hotKeyID = EventHotKeyID(signature: OSType("HSTL".fourCharCodeValue), id: 1)
        let registerStatus = RegisterEventHotKey(
            UInt32(keyCode),
            UInt32(modifiers),
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )
        guard registerStatus == noErr else {
            DebugLogger.shared.log("全局快捷键注册失败: \(registerStatus)")
            return false
        }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<NetworkManager>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in
                    manager.skipCombat()
                }
                return noErr
            },
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        if installStatus != noErr {
            DebugLogger.shared.log("全局快捷键监听安装失败: \(installStatus)")
            unregisterGlobalHotkey()
            return false
        }
        return true
    }

    private func unregisterGlobalHotkey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func parseShortcutKey(_ shortcut: String) -> (keyCode: Int, modifiers: Int)? {
        var modifiers = 0
        var keyCode: Int?

        for component in shortcut.components(separatedBy: "+") {
            let token = component.trimmingCharacters(in: .whitespaces).uppercased()
            guard !token.isEmpty else { return nil }
            switch token {
            case "CMD", "COMMAND": modifiers |= cmdKey
            case "CTRL", "CONTROL": modifiers |= controlKey
            case "OPT", "OPTION", "ALT": modifiers |= optionKey
            case "SHIFT": modifiers |= shiftKey
            default:
                guard keyCode == nil, let parsedKeyCode = keyCodeForString(token) else { return nil }
                keyCode = parsedKeyCode
            }
        }
        guard let keyCode else { return nil }
        return (keyCode, modifiers)
    }

    private func keyCodeForString(_ key: String) -> Int? {
        let keys: [String: Int] = [
            "A": kVK_ANSI_A, "B": kVK_ANSI_B, "C": kVK_ANSI_C, "D": kVK_ANSI_D,
            "E": kVK_ANSI_E, "F": kVK_ANSI_F, "G": kVK_ANSI_G, "H": kVK_ANSI_H,
            "I": kVK_ANSI_I, "J": kVK_ANSI_J, "K": kVK_ANSI_K, "L": kVK_ANSI_L,
            "M": kVK_ANSI_M, "N": kVK_ANSI_N, "O": kVK_ANSI_O, "P": kVK_ANSI_P,
            "Q": kVK_ANSI_Q, "R": kVK_ANSI_R, "S": kVK_ANSI_S, "T": kVK_ANSI_T,
            "U": kVK_ANSI_U, "V": kVK_ANSI_V, "W": kVK_ANSI_W, "X": kVK_ANSI_X,
            "Y": kVK_ANSI_Y, "Z": kVK_ANSI_Z,
            "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3,
            "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7,
            "8": kVK_ANSI_8, "9": kVK_ANSI_9,
            "SPACE": kVK_Space, "ENTER": kVK_Return, "RETURN": kVK_Return,
            "TAB": kVK_Tab, "ESC": kVK_Escape, "ESCAPE": kVK_Escape,
            "F1": kVK_F1, "F2": kVK_F2, "F3": kVK_F3, "F4": kVK_F4,
            "F5": kVK_F5, "F6": kVK_F6, "F7": kVK_F7, "F8": kVK_F8,
            "F9": kVK_F9, "F10": kVK_F10, "F11": kVK_F11, "F12": kVK_F12,
            "LEFT": kVK_LeftArrow, "RIGHT": kVK_RightArrow,
            "UP": kVK_UpArrow, "DOWN": kVK_DownArrow
        ]
        return keys[key.uppercased()]
    }
}

private extension String {
    var fourCharCodeValue: Int {
        guard let data = data(using: .macOSRoman) else { return 0 }
        return data.prefix(4).reduce(0) { ($0 << 8) + Int($1) }
    }
}
