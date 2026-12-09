import Cocoa
import ApplicationServices
import ServiceManagement
import CoreServices

final class Controller: NSObject, NSApplicationDelegate {
    let pointerWindow = PointerWindow()
    var item: NSStatusItem!
    var window: NSWindow!
    var settingsPages: [NSView] = []
    var sidebarButtons: [NSButton] = []
    var statusLabel: NSTextField!
    var modePicker: NSPopUpButton!
    var keyPicker: NSPopUpButton!
    var batteryLabel: NSTextField!
    var loginLabel: NSTextField!
    var menuSwitch: NSButton!
    var batterySwitch: NSButton!
    var dockSwitch: NSButton!
    var loginSwitch: NSButton!
    var batteryPercent: Int?
    var showMenu: Bool { UserDefaults.standard.object(forKey: "showMenu") as? Bool ?? true }
    var showDock: Bool { UserDefaults.standard.object(forKey: "showDock") as? Bool ?? true }
    var showBattery: Bool { UserDefaults.standard.object(forKey: "showBattery") as? Bool ?? true }
    var batteryText: String { batteryPercent.map { "Magic Mouse · \($0)% battery" } ?? "Magic Mouse · battery unavailable" }
    var tap: CFMachPort?
    var source: CFRunLoopSource?
    var enabled = true
    var converting = false
    var centreMode = UserDefaults.standard.bool(forKey: "centreMode")
    var gestureCentre = false
    var gestureModifier: CGEventFlags = []
    var selected: Int = UserDefaults.standard.integer(forKey: "modifier")
    let flags: [CGEventFlags] = [.maskAlternate, .maskControl, .maskShift, .maskCommand, [.maskControl, .maskAlternate], [.maskShift, .maskAlternate], [.maskControl, .maskShift]]
    let names = ["Option", "Control", "Shift", "Command", "Control + Option", "Shift + Option", "Control + Shift"]

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !(0..<flags.count).contains(selected) { selected = 0 }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = MenuIcon.make()
        item.button?.imageScaling = .scaleNone
        // Refresh the installed bundle registration in the user's desktop session.
        _ = LSRegisterURL(Bundle.main.bundleURL as CFURL, true)
        batteryPercent = MouseBattery.percentage()
        applyVisibility()
        if centreMode { TouchMonitor.shared.start() }
        RawMagicMouse.shared.start()
        PointerSettings.shared.connect()
        showSetup()
        install()
        menu()
        Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.batteryPercent = MouseBattery.percentage()
            self?.menu()
        }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let previous = self.monitorStatus
            self.install()
            if previous != self.monitorStatus || self.tap == nil { self.menu() }
        }
    }

    func showSetup() {
        if window == nil { buildSettingsWindow() }
        menu()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func buildSettingsWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 810, height: 650), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Magic Middle Settings"
        window.isReleasedWhenClosed = false
        window.center()
        let sidebar = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 190, height: 650))
        sidebar.material = .sidebar
        sidebar.blendingMode = .behindWindow
        sidebar.state = .followsWindowActiveState
        window.contentView?.addSubview(sidebar)
        let brand = NSTextField(labelWithString: "Magic Middle")
        brand.font = .boldSystemFont(ofSize: 20)
        brand.frame = NSRect(x: 18, y: 590, width: 165, height: 30)
        sidebar.addSubview(brand)
        batteryLabel = NSTextField(wrappingLabelWithString: batteryText)
        batteryLabel.font = .systemFont(ofSize: 12)
        batteryLabel.textColor = .secondaryLabelColor
        batteryLabel.frame = NSRect(x: 18, y: 535, width: 155, height: 45)
        sidebar.addSubview(batteryLabel)
        for (index, entry) in [("Middle Click", "computermouse"), ("Pointer", "cursorarrow"), ("General", "gearshape")].enumerated() {
            let button = NSButton(title: entry.0, target: self, action: #selector(sidebarSelected(_:)))
            button.tag = index
            button.setButtonType(.pushOnPushOff)
            button.bezelStyle = .recessed
            button.alignment = .left
            button.font = .systemFont(ofSize: 14, weight: .medium)
            button.image = NSImage(systemSymbolName: entry.1, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.frame = NSRect(x: 10, y: 475 - index * 46, width: 170, height: 36)
            sidebar.addSubview(button)
            sidebarButtons.append(button)
        }
        let quit = NSButton(title: "Quit Magic Middle", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        quit.bezelStyle = .rounded
        quit.frame = NSRect(x: 12, y: 20, width: 166, height: 32)
        sidebar.addSubview(quit)
        let pointer = pointerWindow.contentView()
        let middle = NSView(frame: NSRect(x:0,y:0,width:620,height:610))
        let general = NSView(frame: middle.frame)
        settingsPages = [middle, pointer, general]
        for page in settingsPages { page.frame.origin = NSPoint(x:190,y:20); window.contentView?.addSubview(page) }
        func label(_ text: String, _ page: NSView, _ y: CGFloat, _ height: CGFloat = 28) -> NSTextField {
            let field = NSTextField(wrappingLabelWithString: text)
            field.frame = NSRect(x:24,y:y,width:572,height:height)
            page.addSubview(field)
            return field
        }
        label("Middle Click", middle, 560, 32).font = .boldSystemFont(ofSize:23)
        _ = label("Choose how you want to middle-click. Changes save automatically.", middle, 508, 40)
        _ = label("Click mode", middle, 450)
        modePicker = NSPopUpButton(frame:NSRect(x:190,y:445,width:400,height:32))
        modePicker.addItems(withTitles:["Keyboard + click", "Centre click — no keyboard"])
        modePicker.target=self; modePicker.action=#selector(windowModeChanged)
        middle.addSubview(modePicker)
        _ = label("Keyboard shortcut", middle, 392)
        keyPicker = NSPopUpButton(frame:NSRect(x:190,y:387,width:400,height:32))
        keyPicker.addItems(withTitles:names.map { $0 + " + click" })
        keyPicker.target=self; keyPicker.action=#selector(windowKeyChanged)
        middle.addSubview(keyPicker)
        _ = label("Keyboard mode: hold the selected modifier key(s) and click.\n\nCentre mode: lift other fingers and physically click the mouse’s centre strip.", middle, 260, 96)
        statusLabel = label("Checking permission…", middle, 185, 54)
        let permission = NSButton(title:"Open Accessibility Settings",target:self,action:#selector(openPermissions))
        permission.bezelStyle = .rounded; permission.frame=NSRect(x:20,y:120,width:255,height:34);middle.addSubview(permission)
        let retry=NSButton(title:"Retry Access",target:self,action:#selector(retryAccess))
        retry.bezelStyle = .rounded;retry.frame=NSRect(x:290,y:120,width:130,height:34);middle.addSubview(retry)
        label("General", general, 560, 32).font = .boldSystemFont(ofSize:23)
        _ = label("Appearance and startup preferences", general, 510)
        func checkbox(_ title:String,_ y:CGFloat,_ action:Selector)->NSButton {
            let button=NSButton(checkboxWithTitle:title,target:self,action:action)
            button.frame=NSRect(x:24,y:y,width:570,height:28);general.addSubview(button);return button
        }
        menuSwitch=checkbox("Show mouse icon in menu bar",450,#selector(changeMenuVisibility))
        batterySwitch=checkbox("Show battery percentage beside menu bar icon",400,#selector(changeBatteryVisibility))
        dockSwitch=checkbox("Show in Dock",350,#selector(changeDockVisibility))
        loginSwitch=checkbox("Start at login",280,#selector(changeLogin))
        loginLabel=label("",general,230,40);loginLabel.font = .systemFont(ofSize:12)
        _ = label("If both icons are hidden, reopen Magic Middle from Applications to access settings.",general,140,58)
        let section = UserDefaults.standard.string(forKey: "settingsSectionName") ?? "Middle Click"
        selectSettingsPage(["Middle Click", "Pointer", "General"].firstIndex(of: section) ?? 0)
    }

    func selectSettingsPage(_ index: Int) {
        guard settingsPages.indices.contains(index) else { return }
        window.makeFirstResponder(nil)
        for (i,page) in settingsPages.enumerated() { page.isHidden = i != index; sidebarButtons[i].state = i == index ? .on : .off }
        UserDefaults.standard.set(["Middle Click", "Pointer", "General"][index],forKey:"settingsSectionName")
        if index == 1 { pointerWindow.activate() }
    }
    @objc func sidebarSelected(_ sender:NSButton) { selectSettingsPage(sender.tag) }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSetup()
        return true
    }

    func install() {
        guard AXIsProcessTrusted() else {
            if let tap = tap {
                CGEvent.tapEnable(tap: tap, enable: false)
                if let source = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
                CFMachPortInvalidate(tap)
                self.tap = nil
                self.source = nil
                converting = false
            }
            return
        }
        guard tap == nil else { return }
        let mask = [CGEventType.leftMouseDown, .leftMouseUp, .leftMouseDragged, .mouseMoved, .rightMouseDragged, .otherMouseDragged, .keyDown].reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
            let controller = Unmanaged<Controller>.fromOpaque(context!).takeUnretainedValue()
            return controller.handle(type, event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        if let tap = tap {
            source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if type == .keyDown {
            let resetFlags: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand]
            if event.getIntegerValueField(.keyboardEventKeycode) == 26 && event.flags.contains(resetFlags) {
                PointerSettings.shared.restore()
                return nil
            }
        }
        if enabled && type == .mouseMoved && MouseSpeed.shared.isMouse(event) && PointerSettings.shared.movement(event) { return nil }
        if [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged].contains(type) {
            MouseSpeed.shared.process(event, enabled: enabled)
        }
        if type == .leftMouseDown || type == .leftMouseUp {
            MouseSpeed.shared.noteClick()
            RawMagicMouse.shared.noteClick()
        }
        if type == .leftMouseDown {
            gestureCentre = centreMode
            gestureModifier = flags[selected]
            converting = enabled && (centreMode ? TouchMonitor.shared.centreActive : event.flags.contains(gestureModifier))
        }
        if converting {
            switch type {
            case .leftMouseDown: event.type = .otherMouseDown
            case .leftMouseDragged: event.type = .otherMouseDragged
            case .leftMouseUp: event.type = .otherMouseUp
            default: return Unmanaged.passUnretained(event)
            }
            event.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            if !gestureCentre { event.flags.remove(gestureModifier) }
            if type == .leftMouseUp { converting = false }
        }
        return Unmanaged.passUnretained(event)
    }

    var modeDescription: String {
        if !enabled { return "Paused" }
        if centreMode { return TouchMonitor.shared.available ? "Centre click — no keyboard" : "No external touch device — reconnect mouse and restart" }
        return "\(names[selected]) + click"
    }

    var monitorStatus: String {
        if !AXIsProcessTrusted() { return "macOS has not granted access to this build. Re-add the app." }
        guard let tap = tap else { return "Access granted. Click monitoring failed — retry or reopen app." }
        if !CGEvent.tapIsEnabled(tap: tap) { return "Click monitoring paused — select Retry Access." }
        return modeDescription
    }

    @objc func retryAccess() {
        if let tap = tap { CGEvent.tapEnable(tap: tap, enable: true) }
        install()
        menu()
        if !AXIsProcessTrusted() {
            let alert = NSAlert()
            alert.messageText = "Refresh access for this version"
            alert.informativeText = "Quit Magic Middle. In System Settings → Privacy & Security → Accessibility, remove the old Magic Middle entry with −, then add Magic Middle from Applications using + and enable it. Reopen the app.\n\nmacOS may retain an older build’s permission after an update. The switch alone does not confirm access for this running build."
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }

    func menu() {
        batteryLabel?.stringValue = batteryText
        menuSwitch?.state = showMenu ? .on : .off
        batterySwitch?.state = showBattery ? .on : .off
        batterySwitch?.isEnabled = showMenu
        dockSwitch?.state = showDock ? .on : .off
        let loginStatus = SMAppService.mainApp.status
        loginSwitch?.state = loginStatus == .enabled ? .on : (loginStatus == .requiresApproval ? .mixed : .off)
        loginLabel?.stringValue = loginStatus == .requiresApproval ? "Approval needed in System Settings → General → Login Items." : (loginStatus == .enabled ? "Enabled for your macOS account." : "Start at login is off.")
        item.button?.title = showBattery ? batteryPercent.map { " \($0)%" } ?? " —" : ""
        item.button?.toolTip = batteryText
        modePicker?.selectItem(at: centreMode ? 1 : 0)
        keyPicker?.selectItem(at: selected)
        keyPicker?.isEnabled = !centreMode
        statusLabel?.stringValue = monitorStatus
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: batteryText, action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        let status = NSMenuItem(title: monitorStatus, action: nil, keyEquivalent: "")
        menu.addItem(status)
        menu.addItem(.separator())
        let toggle = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.target = self
        toggle.state = enabled ? .on : .off
        menu.addItem(toggle)
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        let quit = NSMenuItem(title: "Quit Magic Middle", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        item.menu = menu
    }

    func applyVisibility() {
        item.isVisible = showMenu
        NSApp.setActivationPolicy(showDock ? .regular : .accessory)
    }
    @objc func changeMenuVisibility() {
        UserDefaults.standard.set(menuSwitch.state == .on, forKey: "showMenu")
        applyVisibility(); menu()
    }
    @objc func changeBatteryVisibility() {
        UserDefaults.standard.set(batterySwitch.state == .on, forKey: "showBattery")
        menu()
    }
    @objc func changeDockVisibility() {
        UserDefaults.standard.set(dockSwitch.state == .on, forKey: "showDock")
        applyVisibility(); menu()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    @objc func changeLogin() {
        do {
            if loginSwitch.state == .on {
                if SMAppService.mainApp.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                    if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                }
            } else if SMAppService.mainApp.status != .notRegistered {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change Start at login"
            alert.informativeText = "Keep Magic Middle in Applications and try again.\n\n" + error.localizedDescription
            alert.runModal()
        }
        menu()
    }
    func applicationWillTerminate(_ notification: Notification) { PointerSettings.shared.stop() }
    @objc func openPointerSettings() { showSetup(); selectSettingsPage(1) }
    @objc func openSettings() { showSetup() }
    @objc func windowModeChanged() {
        guard !converting else { menu(); return }
        centreMode = modePicker.indexOfSelectedItem == 1
        UserDefaults.standard.set(centreMode, forKey: "centreMode")
        if centreMode { TouchMonitor.shared.start() }
        menu()
    }
    @objc func windowKeyChanged() {
        guard !converting else { menu(); return }
        selected = keyPicker.indexOfSelectedItem
        UserDefaults.standard.set(selected, forKey: "modifier")
        menu()
    }
    @objc func toggleCentre() {
        guard !converting else { return }
        centreMode.toggle()
        UserDefaults.standard.set(centreMode, forKey: "centreMode")
        if centreMode { TouchMonitor.shared.start() }
        menu()
    }
    @objc func toggleEnabled() { enabled.toggle(); RawMagicMouse.shared.enabled = enabled; menu() }
    @objc func changeModifier(_ sender: NSMenuItem) {
        guard !converting else { return }
        centreMode = false
        UserDefaults.standard.set(false, forKey: "centreMode")
        selected = sender.tag
        UserDefaults.standard.set(selected, forKey: "modifier")
        menu()
    }
    @objc func openPermissions() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

let app = NSApplication.shared
let controller = Controller()
app.delegate = controller
app.setActivationPolicy(.regular)
app.run()
