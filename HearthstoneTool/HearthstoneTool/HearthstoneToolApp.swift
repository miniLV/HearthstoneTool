//
//  HearthstoneToolApp.swift
//  HearthstoneTool
//
//  Created by tyrion.liang on 20x25/8/23.
//

import SwiftUI
import AppKit

enum PanelPreference {
    static let floatingDefaultsKey = "floatingPanelEnabled"
    static let changedNotification = Notification.Name("HearthstonePanelPreferenceChanged")
}

@main
struct HearthstoneToolApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    
    var body: some Scene {
        Settings {
            ControllerSettingsView(networkManager: .shared)
        }
    }
}

class HearthstonePanel: NSPanel {
    static let kHearthstonePanelTitle = "HearthstoneToolPanel"
    private var preferenceObserver: NSObjectProtocol?
    
    init(showSettings: @escaping () -> Void = {}) {
        super.init(contentRect: NSMakeRect(0, 0, 400, 150),
                   styleMask: [.borderless, .nonactivatingPanel],
                  backing: .buffered,
                  defer: false)
        
        self.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.95)
        self.isOpaque = false
        self.hasShadow = true
        
        // 设置圆角
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.cornerRadius = 12
        self.contentView?.layer?.masksToBounds = true
        
        self.isMovableByWindowBackground = true
        applyPresentation(isFloating: Self.isFloatingPreferred)
        preferenceObserver = NotificationCenter.default.addObserver(
            forName: PanelPreference.changedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyPresentation(isFloating: Self.isFloatingPreferred)
        }
        
        // 设置 SwiftUI 内容
        let contentView = NSHostingView(rootView: ContentView(showSettings: showSettings))
        contentView.frame = self.contentView!.bounds
        contentView.autoresizingMask = [.width, .height]
        self.contentView = contentView
        
        // 居中显示
        self.center()
        
        print("Panel 配置完成: level=\(self.level.rawValue), behavior=\(self.collectionBehavior)")
    }
    
    override var canBecomeKey: Bool {
        return true
    }
    
    override var canBecomeMain: Bool {
        return true
    }

    deinit {
        if let preferenceObserver {
            NotificationCenter.default.removeObserver(preferenceObserver)
        }
    }

    static func level(isFloating: Bool) -> NSWindow.Level {
        isFloating ? .floating : .normal
    }

    private static var isFloatingPreferred: Bool {
        UserDefaults.standard.object(forKey: PanelPreference.floatingDefaultsKey) as? Bool ?? true
    }

    private func applyPresentation(isFloating: Bool) {
        level = Self.level(isFloating: isFloating)
        var behavior = collectionBehavior
        if isFloating {
            behavior.insert([.fullScreenAuxiliary, .canJoinAllSpaces])
        } else {
            behavior.remove([.fullScreenAuxiliary, .canJoinAllSpaces])
        }
        collectionBehavior = behavior
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: HearthstonePanel?
    private var settingsWindowController: NSWindowController?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [PanelPreference.floatingDefaultsKey: true])
        // 创建并显示面板
        panel = HearthstonePanel { [weak self] in
            guard let self else { return }
            self.showSettingsWindow()
        }
        panel?.makeKeyAndOrderFront(nil)
        
        // 确保应用不会因为没有窗口而退出
        NSApp.setActivationPolicy(.regular)
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let panel = panel {
            panel.makeKeyAndOrderFront(nil)
        }
        return true
    }

    func showSettingsWindow() {
        if let settingsWindowController {
            settingsWindowController.showWindow(nil)
            settingsWindowController.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 660),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        settingsWindow.title = "本地控制器设置"
        settingsWindow.level = .floating
        settingsWindow.contentView = NSHostingView(
            rootView: ControllerSettingsView(networkManager: .shared)
        )
        settingsWindow.center()

        let controller = NSWindowController(window: settingsWindow)
        settingsWindowController = controller
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
