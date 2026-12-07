import AppKit
import SwiftUI
import Combine
import Speech

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var model: AppModel!
    private var window: NSWindow?
    private var panel: FloatingPanel?
    private var overlayToken = UUID()
    private var statusItem: NSStatusItem?
    private var subscriptions = Set<AnyCancellable>()
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        model = AppModel()
        model.settings.applyAppearance()
        InputMethodBridge.shared.model = model
        
        setupPanel()
        
        model.showOverlay = { [weak self] in self?.showOverlay() }
        model.hideOverlay = { [weak self] in self?.hideOverlay() }
        model.openSettings = { [weak self] in self?.showSettings() }
        // Publish an IMK server only after its model and HUD are fully wired.
        InputMethodBridge.shared.start()
        _ = InputMethodBridge.dedupeEnabled()
        
        // Handle menu bar status item
        model.settings.$showMenuBarIcon
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateStatusItem() }
            .store(in: &subscriptions)
        
        model.settings.$enabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateStatusItem() }
            .store(in: &subscriptions)
        
        model.$phase
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateStatusItem() }
            .store(in: &subscriptions)
        
        updateStatusItem()
        installMainMenu()
        
        // Open settings only if explicitly launched with preference flags
        if CommandLine.arguments.contains("--preferences") || CommandLine.arguments.contains("--settings") {
            showSettings()
        }
    }
    
    private func updateStatusItem() {
        guard model != nil else { return }
        let shouldShow = model.settings.showMenuBarIcon

        if shouldShow {
            if statusItem == nil {
                statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                statusItem?.button?.toolTip = "ThaiFlow · 泰语语音输入"
            }
            let button = statusItem?.button
            if !model.settings.enabled {
                button?.image = NSImage(systemSymbolName: "pause.circle", accessibilityDescription: "ThaiFlow 已暂停")
            } else if let icon = waveformIcon() {
                button?.image = icon
            } else {
                button?.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "ThaiFlow")
            }
            rebuildMenu()
        } else {
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }

    private func waveformIcon() -> NSImage? {
        guard let icon = Bundle.main.image(forResource: "InputMenu") else { return nil }
        icon.isTemplate = true
        icon.size = NSSize(width: 18, height: 18)
        return icon
    }
    
    private func installMainMenu() {
        let main = NSMenu()
        let application = NSMenuItem()
        let appMenu = NSMenu(title: "ThaiFlow")
        add("ThaiFlow 设置…", #selector(settingsAction), to: appMenu, key: ",")
        add("显示转写浮窗", #selector(overlayAction), to: appMenu)
        appMenu.addItem(.separator())
        add("退出 ThaiFlow", #selector(quitAction), to: appMenu, key: "q")
        application.submenu = appMenu
        main.addItem(application)
        
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "编辑")
        for (title, selector, key) in [("撤销", "undo:", "z"), ("剪切", "cut:", "x"), ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(NSMenuItem(title: title, action: Selector(selector), keyEquivalent: key))
        }
        editItem.submenu = edit
        main.addItem(editItem)
        
        let windowItem = NSMenuItem()
        let windows = NSMenu(title: "窗口")
        windows.addItem(NSMenuItem(title: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowItem.submenu = windows
        main.addItem(windowItem)
        
        NSApp.mainMenu = main
    }
    
    private func rebuildMenu() {
        guard let statusItem else { return }
        let menu = NSMenu()
        
        let title = NSMenuItem(title: "ThaiFlow · 泰语流式输入法", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        
        let modeItem = NSMenuItem(
            title: model.inputMethodSelected ? "模式：系统输入法 (已激活)" : "模式：全局快捷键",
            action: nil,
            keyEquivalent: ""
        )
        modeItem.isEnabled = false
        menu.addItem(modeItem)
        
        menu.addItem(.separator())
        add(model.settings.enabled ? "暂停语音输入" : "恢复语音输入", #selector(toggleEnabled), to: menu)
        add("打开 ThaiFlow 设置…", #selector(settingsAction), to: menu, key: ",")
        add("显示转写浮窗", #selector(overlayAction), to: menu)
        
        if model.active {
            add("取消当前录音", #selector(cancelAction), to: menu)
        }
        
        menu.addItem(.separator())
        add("退出 ThaiFlow", #selector(quitAction), to: menu, key: "q")
        statusItem.menu = menu
    }
    
    private func add(_ title: String, _ action: Selector, to menu: NSMenu, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }
    
    @objc private func settingsAction() { showSettings() }
    @objc private func overlayAction() { showOverlay() }
    @objc private func toggleEnabled() { model.settings.enabled.toggle() }
    @objc private func cancelAction() { model.cancelIfActive() }
    @objc private func quitAction() { NSApp.terminate(nil) }
    
    func showSettings() {
        if window == nil {
            let root = SettingsView(model: model, settings: model.settings, permissions: model.permissions)
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 740, height: 600),
                styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            w.title = "ThaiFlow 设置"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: root)
            w.minSize = NSSize(width: 740, height: 580)
            w.center()
            w.delegate = self
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.orderFrontRegardless()
        window?.makeKeyAndOrderFront(nil)
    }
    
    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
    
    private func setupPanel() {
        let w: CGFloat = 320
        let h: CGFloat = 72
        let p = FloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: w, height: h),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isFloatingPanel = true
        p.level = NSWindow.Level(Int(CGWindowLevelForKey(.statusWindow)))
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.ignoresMouseEvents = true
        p.isMovableByWindowBackground = false
        p.contentView = NSHostingView(rootView: CapsuleHUDView(model: model))
        p.isReleasedWhenClosed = false
        
        // Pre-warm SwiftUI hosting view and layer tree off-screen
        p.alphaValue = 0
        p.orderFrontRegardless()
        p.orderOut(nil)
        p.alphaValue = 1.0
        
        panel = p
    }
    
    func showOverlay() {
        let w: CGFloat = 320
        let h: CGFloat = 72
        if panel == nil {
            setupPanel()
        }
        overlayToken = UUID()
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
            let rect = screen.visibleFrame
            panel?.setFrame(NSRect(x: round(rect.midX - (w / 2)), y: round(rect.minY + 42), width: w, height: h), display: true)
        }
        guard let panel else { return }
        if !panel.isVisible || panel.alphaValue < 0.05 {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                panel.animator().alphaValue = 1.0
            }
        } else {
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
        }
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.displayIfNeeded()
    }

    func hideOverlay() {
        guard let panel, panel.isVisible else { return }
        let token = overlayToken
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.overlayToken == token else { return }
                self.panel?.orderOut(nil)
                self.panel?.alphaValue = 1.0
            }
        })
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        model.shutdown()
    }
}

if CommandLine.arguments.contains("--register-input-method") || CommandLine.arguments.contains("--repair-input-sources") {
    print(InputMethodBridge.repairInstalled())
} else if CommandLine.arguments.contains("--diagnostics") {
    let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "th-TH"))
    print("ThaiFlow 0.5.1")
    print("Thai locale: \(recognizer != nil)")
    print("Speech available: \(recognizer?.isAvailable == true)")
    print("On-device support: \(recognizer?.supportsOnDeviceRecognition == true)")
    print("Microphones available: \(Microphone.all().count)")
    print("Input Method selected: \(InputMethodBridge.isSelected())")
    print("ThaiFlow mode copies: \(InputMethodBridge.duplicateModeCount())")
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
