import AppKit
import ServiceManagement
import InputSwitchCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Input Switch")
    private lazy var journal = FileMappingJournal(url: directory.appendingPathComponent("mapping-recovery.json"))
    private lazy var session = NativeCapsSession(backend: PhysicalMappingBackend(backend: HidutilMappingBackend(), inventory: {
        try Self.checkOtherInstances()
        return try KeyboardDiscovery.list()
    }), journal: journal)
    private var settings: SettingsStore?
    private var controller: NativeIntentController?
    private var watcher: DeviceWatcher?
    private var instanceLock: InstanceLock?
    private let login = LoginControl.system()
    private var statusItem: NSStatusItem!
    private var message = "已关闭"
    private var fatalError: Error?
    private var quitting = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: 26)
        let menu = NSMenu(); menu.autoenablesItems = false; menu.delegate = self; statusItem.menu = menu
        do {
            instanceLock = try InstanceLock(url: directory.appendingPathComponent("instance.lock"))
            settings = try SettingsStore(url: directory.appendingPathComponent("settings.json"))
            try configureBinding()
            try controller?.start()
        } catch {
            message = error.localizedDescription
            if instanceLock == nil || settings == nil { fatalError = error }
        }
        refresh()
    }
    private static func checkOtherInstances() throws {
        let own = NSRunningApplication.runningApplications(withBundleIdentifier: "top.nibbin.InputSwitch")
        let legacy = NSRunningApplication.runningApplications(withBundleIdentifier: "top.nibbin.PinyinRelay")
        guard own.count <= 1, legacy.isEmpty else { throw NativeCapsMapping.Failure.conflict }
    }
    private func configureBinding() throws {
        watcher = nil; controller = nil
        guard let settings, let binding = settings.binding else { return }
        controller = NativeIntentController(session: session, intent: settings, binding: binding)
        watcher = try DeviceWatcher(binding: binding) { [weak self] in
            // Defer to the next main-loop turn. No input callback or timer.
            DispatchQueue.main.async { self?.deviceChanged() }
        }
    }
    private func deviceChanged() {
        guard !quitting, fatalError == nil else { return }
        do {
            try controller?.deviceChanged(isRegistryPresent: KeyboardDiscovery.isRegistryPresent)
            if session.isActive { message = "已开启" }
        } catch { message = error.localizedDescription }
        refresh()
    }
    func menuNeedsUpdate(_ menu: NSMenu) { refresh() }
    private func refresh() {
        guard let menu = statusItem?.menu else { return }
        let active = session.isActive
        statusItem.button?.image = StatusIcon.image(active: active)
        statusItem.button?.title = ""
        let status = active ? "已开启" : message
        statusItem.button?.toolTip = "输入法切换：" + status
        statusItem.button?.setAccessibilityLabel("输入法切换：" + status)
        menu.removeAllItems()
        if let fatalError {
            add("配置未就绪…", #selector(showProblem), to: menu)
            message = fatalError.localizedDescription
        } else {
            add((settings?.desired == true || active) ? "关闭" : "开启", (settings?.desired == true || active) ? #selector(disable) : #selector(enable), to: menu)
            if session.hasRecovery && !active { add("恢复", #selector(recover), to: menu) }
            else if controller?.blocked == true && settings?.desired == true { add("检查后重试开启…", #selector(enable), to: menu) }
            let keyboard = add("键盘…", #selector(selectKeyboard), to: menu)
            keyboard.isEnabled = !active && settings?.desired != true && !session.hasRecovery
        }
        let loginItem = add("登录时启动", #selector(toggleLogin), to: menu)
        loginItem.state = login.state == .enabled ? .on : (login.state == .approvalRequired ? .mixed : .off)
        if login.state == .approvalRequired { add("在系统设置中批准登录项…", #selector(openLoginSettings), to: menu) }
        add("说明", #selector(showHelp), to: menu)
        menu.addItem(.separator())
        add("退出", #selector(quit), key: "q", to: menu)
    }
    @discardableResult private func add(_ title: String, _ action: Selector, key: String = "", to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self; menu.addItem(item); return item
    }
    @discardableResult
    private func showDialog(_ title: String, _ body: String = "",
                            buttons: [String], accessory: NSView? = nil) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = title
        if !body.isEmpty { alert.informativeText = body }
        alert.accessoryView = accessory
        for button in buttons { alert.addButton(withTitle: button) }
        return alert.runModal()
    }

    private func displayName(for keyboard: KeyboardCandidate) -> String {
        let connection: String
        switch keyboard.transport {
        case "Bluetooth", "Bluetooth Low Energy": connection = "蓝牙"
        case "SPI": connection = "内置"
        default: connection = keyboard.transport
        }
        return "\(keyboard.name)（\(connection)）"
    }

    @objc private func selectKeyboard() {
        guard settings?.desired != true, !session.isActive, !session.hasRecovery, fatalError == nil else { return }
        do {
            try Self.checkOtherInstances()
            let services = try KeyboardDiscovery.list()
            let devices = KeyboardCandidate.selectable(services.map(\.candidate))
            guard !devices.isEmpty else { throw NativeCapsMapping.Failure.ambiguousDevice }
            let picker = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 220, height: 28))
            picker.cell?.lineBreakMode = .byTruncatingTail
            picker.addItem(withTitle: "请选择…")
            let names = devices.map(displayName(for:))
            let repeated = Set(Dictionary(grouping: names, by: { $0 }).filter { $0.value.count > 1 }.keys)
            var titles: Set<String> = ["请选择…"]
            for (device, name) in zip(devices, names) {
                let base = repeated.contains(name) ? "\(name) · \(String(device.location, radix: 16))" : name
                var title = base
                var occurrence = 1
                while !titles.insert(title).inserted {
                    occurrence += 1
                    title = "\(base) #\(occurrence)"
                }
                picker.addItem(withTitle: title)
                picker.lastItem?.toolTip = title
            }
            let choice = showDialog("选择键盘", buttons: ["选择", "取消"], accessory: picker)
            guard choice == .alertFirstButtonReturn, picker.indexOfSelectedItem > 0 else { return }
            let selected = devices[picker.indexOfSelectedItem - 1]
            guard KeyboardCandidate.selectable(try KeyboardDiscovery.list().map(\.candidate)).contains(selected) else { throw NativeCapsMapping.Failure.changedExternally }
            try settings?.select(selected.binding)
            try configureBinding()
            message = "已选择键盘 · 尚未开启"
        } catch { showError(error) }
        refresh()
    }
    @objc private func enable() {
        guard fatalError == nil else { return }
        if settings?.binding == nil { selectKeyboard() }
        guard controller != nil else { return }
        if session.hasRecovery { recover(); return }
        let choice = showDialog("开启输入法切换？", "请先关闭大写锁定。开启后，中/英键会发出 F18，不再锁定大写。", buttons: ["开启", "取消"])
        guard choice == .alertFirstButtonReturn else { return }
        do { try Self.checkOtherInstances(); try controller?.enable(); message = "已开启" }
        catch { showError(error) }
        refresh()
    }
    @objc private func disable() {
        do {
            // OFF is written before recovery even when the device is absent or conflicted.
            if let controller { try controller.disable() }
            else { try settings?.save(false); try session.restore() }
            message = "已关闭"
        } catch { showError(error) }
        refresh()
    }
    @objc private func recover() {
        let choice = showDialog("恢复键盘映射？", "只撤销本工具的改键。旧连接已断开时，只清理记录。", buttons: ["恢复", "取消"])
        guard choice == .alertFirstButtonReturn else { return }
        do {
            if let controller { try controller.recover(isRegistryPresent: KeyboardDiscovery.isRegistryPresent) }
            else {
                try settings?.save(false)
                try session.recover(isRegistryPresent: KeyboardDiscovery.isRegistryPresent)
            }
            message = "已恢复 · 可重新选择键盘"
        } catch { showError(error) }
        refresh()
    }
    @objc private func toggleLogin() {
        do {
            try login.setEnabled(login.state != .enabled && login.state != .approvalRequired)
            if login.state == .approvalRequired { openLoginSettings() }
        } catch { showError(error) }
        refresh()
    }
    @objc private func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
    @objc private func showProblem() { if let fatalError { showError(fatalError) } }
    private func showError(_ error: Error) {
        message = error.localizedDescription
        showDialog("操作未完成", message, buttons: ["知道了"])
    }
    @objc private func showHelp() {
        showDialog("说明", """
        1. 在连着键盘的 Mac 上选键盘，点「开启」。
        2. 把「选择上一个输入法」设为 F18。共享键盘的 Mac 都要设。
        """, buttons: ["知道了"])
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        quitting = true
        if session.isActive {
            do { try controller?.quit(); return .terminateNow }
            catch { showError(error); quitting = false; return .terminateCancel }
        }
        if session.hasRecovery && instanceLock != nil {
            let choice = showDialog("还有改键待恢复", "可以现在恢复，也可以保留记录后退出。", buttons: ["恢复并退出", "取消", "直接退出"])
            switch choice {
            case .alertFirstButtonReturn:
                do { try session.restore(); return .terminateNow }
                catch { showError(error); quitting = false; return .terminateCancel }
            case .alertSecondButtonReturn: quitting = false; return .terminateCancel
            default: break
            }
        }
        return .terminateNow
    }
    @objc private func quit() { NSApp.terminate(nil) }
}
