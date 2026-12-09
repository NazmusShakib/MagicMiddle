import Cocoa
import ApplicationServices
import IOKit
import IOKit.hid

final class PointerSettings: NSObject {
    static let shared = PointerSettings()
    enum Control: String { case speed, acceleration, linear }
    var supportsSpeed: Bool { baseline["HIDPointerResolution"] != nil && baseline[accelerationKey] != nil }
    var supportsAcceleration: Bool { baseline[accelerationKey] != nil }
    var supportsLinear: Bool { baseline["HIDUseLinearScalingMouseAcceleration"] != nil }
    private let defaults = UserDefaults.standard
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias Services = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias Copy = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias Set = @convention(c) (CFTypeRef, CFString, CFTypeRef) -> Bool
    private let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
    private var client: CFTypeRef?
    private var service: CFTypeRef?
    private var accelerationService: CFTypeRef?
    private var baseline: [String: NSNumber] = [:]
    private var deviceKey = ""
    private var accelerationKey = "HIDMouseAcceleration"
    var status = "Connect a Magic Mouse to adjust pointer settings."
    var onChange: (() -> Void)?
    var speed: Double { get { defaults.object(forKey: "pointerSpeed") as? Double ?? 0.1 } set { defaults.set(newValue, forKey: "pointerSpeed") } }
    var acceleration: Double { get { defaults.object(forKey: "pointerAcceleration") as? Double ?? 0.6875 } set { defaults.set(newValue, forKey: "pointerAcceleration") } }
    var disabled: Bool { get { defaults.bool(forKey: "pointerDisableAcceleration") } set { defaults.set(newValue, forKey: "pointerDisableAcceleration") } }
    var custom: Bool { get { defaults.bool(forKey: "pointerCustom") } set { defaults.set(newValue, forKey: "pointerCustom") } }
    var scrollMode: Int { get { defaults.integer(forKey: "pointerScrollMode") } set { defaults.set(newValue, forKey: "pointerScrollMode") } }
    var hover: Bool { get { defaults.bool(forKey: "pointerHover") } set { defaults.set(newValue, forKey: "pointerHover") } }
    var connected: Bool { service != nil }
    private var anchor: CGPoint?
    private var hoverWork: DispatchWorkItem?
    private var lastHoverWindow: AXUIElement?

    static func isAccelerationControl(_ key: String) -> Bool {
        ["HIDMouseAcceleration", "HIDPointerAcceleration", "HIDUseLinearScalingMouseAcceleration"].contains(key)
    }
    private func targetService(for key: String) -> CFTypeRef? {
        if key == accelerationKey || Self.isAccelerationControl(key) { return accelerationService ?? service }
        return service
    }
    private func property(_ key: String, of device: CFTypeRef? = nil) -> CFTypeRef? {
        guard let library, let fn = dlsym(library, "IOHIDServiceClientCopyProperty"), let target = device ?? targetService(for: key) else { return nil }
        let copy = unsafeBitCast(fn, to: Copy.self)
        if let value = copy(target, key as CFString)?.takeRetainedValue() { return value }
        if key != "HIDEventServiceProperties", let properties = copy(target, "HIDEventServiceProperties" as CFString)?.takeRetainedValue() as? [String: Any] {
            return properties[key] as CFTypeRef?
        }
        return nil
    }
    private func writeRaw(_ key: String, _ value: NSNumber) -> Bool {
        guard let library, let fn = dlsym(library, "IOHIDServiceClientSetProperty"), let target = targetService(for: key) else { return false }
        _ = unsafeBitCast(fn, to: Set.self)(target, key as CFString, value)
        return (property(key) as? NSNumber)?.int64Value == value.int64Value
    }
    // Refresh the accelerator after changing resolution; otherwise the driver may
    // report the new resolution while continuing to use the old movement curve.
    static func updateResolution(writeResolution: () -> Bool, refreshAcceleration: () -> Bool) -> Bool {
        guard writeResolution() else { return false }
        return refreshAcceleration()
    }
    private func write(_ key: String, _ value: NSNumber) -> Bool {
        if key == "HIDPointerResolution" {
            guard let currentAcceleration = property(accelerationKey) as? NSNumber else { return false }
            return Self.updateResolution(writeResolution: { self.writeRaw(key, value) }, refreshAcceleration: { self.writeRaw(self.accelerationKey, currentAcceleration) })
        }
        return writeRaw(key,value)
    }
    static func accelerationProperty(declared: String?, readable: (String) -> Bool) -> String? {
        var candidates = [String]()
        if let declared { candidates.append(declared) }
        candidates += ["HIDPointerAcceleration", "HIDMouseAcceleration"]
        return candidates.first(where: readable)
    }
    func connect() {
        guard let library, let create = dlsym(library, "IOHIDEventSystemClientCreate"), let list = dlsym(library, "IOHIDEventSystemClientCopyServices") else { status = "Pointer control is unavailable on this macOS version."; return }
        if client == nil { client = unsafeBitCast(create, to: Create.self)(nil)?.takeRetainedValue() }
        if client == nil, let simple = dlsym(library, "IOHIDEventSystemClientCreateSimpleClient") {
            client = unsafeBitCast(simple, to: Create.self)(nil)?.takeRetainedValue()
        }
        guard let client, let services = unsafeBitCast(list, to: Services.self)(client)?.takeRetainedValue() as? [AnyObject] else { status = "macOS has not exposed pointer controls. Grant Accessibility and reopen Pointer settings."; return }
        // macOS can expose Magic Mouse as digitizer + management clients instead
        // of a Generic Desktop mouse client. Select by available controls.
        let mouseServices = services.filter { (property("Product", of: $0) as? String ?? "").localizedCaseInsensitiveContains("Magic Mouse") }
        let resolutionServices = mouseServices.filter { property("HIDPointerResolution", of: $0) is NSNumber }
        let accelerationServices = mouseServices.filter { device in
            property("HIDMouseAcceleration", of: device) is NSNumber || property("HIDPointerAcceleration", of: device) is NSNumber
        }
        guard resolutionServices.count == 1, accelerationServices.count == 1 else {
            service = nil; accelerationService = nil; baseline = [:]
            status = "Cannot uniquely identify mouse controls (speed: \(resolutionServices.count), acceleration: \(accelerationServices.count)). Connect one Magic Mouse."
            return
        }
        let resolutionDevice = resolutionServices[0]
        let accelerationDevice = accelerationServices[0]
        func identity(_ device: CFTypeRef) -> String? {
            guard let serial = property("SerialNumber", of: device) as? String else { return nil }
            return serial.uppercased().filter { $0.isLetter || $0.isNumber }
        }
        if let first = identity(resolutionDevice), let second = identity(accelerationDevice), first != second {
            service = nil; accelerationService = nil; baseline = [:]
            status = "Mouse control services belong to different devices. No changes applied."
            return
        }
        service = resolutionDevice
        accelerationService = accelerationDevice
        let declared = property("HIDPointerAccelerationType", of: resolutionDevice) as? String
        // Management services also expose the generic system pointer value. Prefer
        // the mouse-specific value, which the desktop diagnostic reports as 3.0.
        accelerationKey = Self.accelerationProperty(declared: declared ?? "HIDMouseAcceleration", readable: { self.property($0, of: accelerationDevice) is NSNumber }) ?? "HIDMouseAcceleration"
        deviceKey = "pointerBaseline.v25." + (identity(resolutionDevice) ?? "SingleMagicMouse")
        if !defaults.bool(forKey: "pointerServiceLayout25") {
            custom = false
            defaults.removeObject(forKey: "pointerAppliedControls")
            defaults.set(true, forKey: "pointerServiceLayout25")
        }
        if let saved = defaults.dictionary(forKey: deviceKey) as? [String: NSNumber] { baseline = saved }
        else {
            baseline = [:]
            for key in [accelerationKey, "HIDPointerResolution", "HIDUseLinearScalingMouseAcceleration"] { if let n = property(key) as? NSNumber { baseline[key] = n } }
        }
        for key in [accelerationKey, "HIDPointerResolution", "HIDUseLinearScalingMouseAcceleration"] {
            if baseline[key] == nil, let value = property(key) as? NSNumber { baseline[key] = value }
        }
        status = supportsSpeed && supportsAcceleration ? "Magic Mouse controls connected: speed and acceleration services ready." : "Mouse connected, but its acceleration property could not be read. No speed adjustment can be verified."
        let retained = (defaults.stringArray(forKey: "pointerAppliedControls") ?? []).filter { $0 != "speed" }
        defaults.set(retained,forKey:"pointerAppliedControls")
        custom = !retained.isEmpty
        if custom { apply() }
        else {
            acceleration = (property(accelerationKey) as? NSNumber).map { max(0, min(40, $0.doubleValue / 65536)) } ?? acceleration
            if let resolution = property("HIDPointerResolution") as? NSNumber, resolution.doubleValue > 0 {
                speed = max(0, min(1, (65536 / resolution.doubleValue - 1 / 1200.0) / (1 / 40.0 - 1 / 1200.0)))
            }
            disabled = (property("HIDUseLinearScalingMouseAcceleration") as? NSNumber)?.boolValue ?? false
        }
    }
    static func resolution(forSpeed speed: Double) -> Double {
        let bounded = speed.isFinite ? max(0, min(1, speed)) : 0
        return 1 / (1 / 1200.0 + bounded * (1 / 40.0 - 1 / 1200.0))
    }
    static func writableControls(speed: Bool, acceleration: Bool, linear: Bool) -> [Control] {
        var controls: [Control] = []
        if speed { controls.append(.speed) }
        if acceleration { controls.append(.acceleration) }
        if linear { controls.append(.linear) }
        return controls
    }
    func apply(_ requested: Control? = nil) {
        guard connected else { status = "No Magic Mouse pointer service. Reconnect it and reopen Pointer settings."; onChange?(); return }
        let supported = Self.writableControls(speed: supportsSpeed, acceleration: supportsAcceleration, linear: supportsLinear)
        var savedControls = defaults.stringArray(forKey: "pointerAppliedControls") ?? []
        let controls = requested.map { [$0] } ?? (savedControls.isEmpty ? supported : savedControls.compactMap { Control(rawValue: $0) })
        var messages: [String] = []
        for control in controls {
            guard supported.contains(control) else { messages.append("\(control.rawValue.capitalized) is unavailable on this device."); continue }
            let key: String
            let value: NSNumber
            switch control {
            case .speed: key = "HIDPointerResolution"; value = NSNumber(value: Int(Self.resolution(forSpeed: speed) * 65536))
            case .acceleration: key = accelerationKey; value = NSNumber(value: Int(max(0,min(40,acceleration)) * 65536))
            case .linear: key = "HIDUseLinearScalingMouseAcceleration"; value = NSNumber(value: disabled ? 1 : 0)
            }
            guard let previous = property(key) as? NSNumber else { messages.append("Could not read \(control.rawValue); unchanged."); continue }
            defaults.set(baseline, forKey: deviceKey)
            if write(key,value) {
                if !savedControls.contains(control.rawValue) { savedControls.append(control.rawValue) }
                messages.append("\(control.rawValue.capitalized) value applied and read back.")
            } else {
                let restored = write(key,previous)
                messages.append(restored ? "macOS rejected \(control.rawValue); previous value restored." : "Could not verify \(control.rawValue). Reconnect mouse and reset.")
                // Reflect the actual reported value instead of leaving a rejected slider value visible.
                if let actual = property(key) as? NSNumber {
                    switch control {
                    case .speed:
                        if actual.doubleValue > 0 { speed = max(0,min(1,(65536 / actual.doubleValue - 1 / 1200.0) / (1 / 40.0 - 1 / 1200.0))) }
                    case .acceleration: acceleration = max(0,min(40,actual.doubleValue / 65536))
                    case .linear: disabled = actual.boolValue
                    }
                }
            }
        }
        defaults.set(savedControls,forKey:"pointerAppliedControls")
        custom = !savedControls.isEmpty
        status = messages.isEmpty ? "No supported pointer adjustment selected." : messages.joined(separator: " ")
        onChange?()
    }
    private func restoreValues() -> Bool {
        var success = true
        // Restore resolution first, then the saved acceleration, so the final curve
        // is rebuilt from both original values regardless of dictionary ordering.
        let ordered = ["HIDPointerResolution", accelerationKey, "HIDUseLinearScalingMouseAcceleration"]
        for key in ordered { if let value = baseline[key], !write(key,value) { success = false } }
        return success
    }
    func restore() {
        MouseSpeed.shared.multiplier = 1
        let success = connected && !baseline.isEmpty && restoreValues()
        if success { defaults.removeObject(forKey: deviceKey); defaults.removeObject(forKey: "pointerAppliedControls"); custom = false; connect(); status = "Restored pointer values captured before Magic Middle adjustments." }
        else { status = "Could not restore pointer values. Reconnect the mouse and retry." }
        scrollMode = 0; hover = false; hoverWork?.cancel(); anchor = nil
        onChange?()
    }
    func stop() { hoverWork?.cancel(); if custom { _ = restoreValues() } }
    func movement(_ event: CGEvent) -> Bool {
        let modifiers: [CGEventFlags] = [[], .maskAlternate, .maskControl, .maskShift, .maskCommand]
        let mode = scrollMode
        if (1..<modifiers.count).contains(mode), event.flags.contains(modifiers[mode]) {
            hoverWork?.cancel()
            let dx = event.getIntegerValueField(.mouseEventDeltaX)
            let dy = event.getIntegerValueField(.mouseEventDeltaY)
            if anchor == nil { anchor = CGPoint(x: event.location.x - CGFloat(dx), y: event.location.y - CGFloat(dy)) }
            if let anchor { CGWarpMouseCursorPosition(anchor) }
            if let scroll = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(clamping: -dy), wheel2: Int32(clamping: -dx), wheel3: 0) {
                scroll.location = anchor ?? event.location
                scroll.flags = event.flags.subtracting(modifiers[mode])
                scroll.post(tap: .cghidEventTap)
            }
            return true
        }
        anchor = nil
        hoverWork?.cancel()
        guard hover, !event.flags.contains(.maskControl) else { return false }
        let point = event.location
        let work = DispatchWorkItem { [weak self] in self?.focus(at: point) }
        hoverWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
        return false
    }
    private func focus(at point: CGPoint) {
        guard hover, AXIsProcessTrusted(), !CGEventSource.flagsState(.combinedSessionState).contains(.maskControl) else { return }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.15)
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &element) == .success, let element else { return }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &value) == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return }
        let window = unsafeBitCast(value, to: AXUIElement.self)
        if let previous = lastHoverWindow, CFEqual(previous, window) { return }
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        guard pid != ProcessInfo.processInfo.processIdentifier else { return }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        let result = AXUIElementSetAttributeValue(app, kAXFocusedWindowAttribute as CFString, window)
        if result == .success { lastHoverWindow = window }
        else {
            status = "The hovered app does not accept focus without activation. No window was raised."
            onChange?()
        }
        // Deliberately do not issue AXRaise or activate: preserve window stacking order.
    }
}

// Software speed never guesses a device from recent activity: each event needs
// a nonzero HID sender ID whose registry ancestry identifies it as a mouse.
// Suppress added motion around clicks, not the underlying system movement.
// Main-run-loop only. Deliberate movement releases protection for dragging.
struct ClickMotionGuard {
    private var deadline: TimeInterval = 0
    private var displacement = CGPoint.zero
    private(set) var generation: UInt64 = 0
    mutating func clicked(now: TimeInterval, interval: TimeInterval) {
        deadline = now + interval
        displacement = .zero
        generation &+= 1
    }
    mutating func permits(_ delta: CGPoint, now: TimeInterval) -> Bool {
        guard now < deadline else { return true }
        displacement.x += delta.x
        displacement.y += delta.y
        guard hypot(displacement.x, displacement.y) >= 12 else { return false }
        deadline = 0
        return true
    }
}

final class MouseSpeed {
    static let shared = MouseSpeed()
    private var clickGuard = ClickMotionGuard()
    func noteClick() {
        clickGuard.clicked(now: ProcessInfo.processInfo.systemUptime, interval: NSEvent.doubleClickInterval)
        previous = nil
    }
    var multiplier: Double {
        get { let n = UserDefaults.standard.object(forKey: "mouseSoftwareMultiplier") as? Double ?? 1; return n.isFinite ? max(1,min(10,n)) : 1 }
        set { UserDefaults.standard.set(max(1,min(10,newValue)),forKey:"mouseSoftwareMultiplier"); previous = nil }
    }
    private typealias CopyEvent = @convention(c)(CGEvent) -> Unmanaged<CFTypeRef>?
    private typealias Sender = @convention(c)(CFTypeRef) -> UInt64
    private let graphics = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics",RTLD_LAZY)
    private let hid = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit",RTLD_LAZY)
    private var cache: [UInt64:Bool] = [:]
    private var previous: CGPoint?
    private var previousSender: UInt64 = 0
    private var lastTime: CGEventTimestamp = 0
    var status = "1× keeps normal speed. Trackpads and unidentified input are unchanged."
    static func classify(names: [String]) -> Bool {
        let name=names.joined(separator:" ").lowercased()
        if name.contains("trackpad") || name.contains("touchpad") { return false }
        return name.contains("mouse")
    }
    private func sender(_ event:CGEvent) -> UInt64 {
        guard let graphics,let hid,let copy=dlsym(graphics,"CGEventCopyIOHIDEvent"),let get=dlsym(hid,"IOHIDEventGetSenderID"),let raw=unsafeBitCast(copy,to:CopyEvent.self)(event)?.takeRetainedValue() else {return 0}
        return unsafeBitCast(get,to:Sender.self)(raw)
    }
    func isMouse(_ event:CGEvent) -> Bool { identifiedMouse(sender(event)) }
    private func identifiedMouse(_ id:UInt64) -> Bool {
        guard id != 0 else {return false}
        if let known=cache[id] {return known}
        var node=IOServiceGetMatchingService(kIOMainPortDefault,IORegistryEntryIDMatching(id))
        guard node != 0 else {return false}
        var names:[String]=[]
        for _ in 0..<8 {
            var name=[CChar](repeating:0,count:128)
            if IORegistryEntryGetName(node,&name)==KERN_SUCCESS {names.append(String(cString:name))}
            for key in ["Product","ProductName","Accessory Category"] {
                if let text=IORegistryEntryCreateCFProperty(node,key as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? String {names.append(text)}
            }
            var parent:io_registry_entry_t=0
            let result=IORegistryEntryGetParentEntry(node,kIOServicePlane,&parent)
            IOObjectRelease(node)
            if result != KERN_SUCCESS {node=0;break}
            node=parent
        }
        if node != 0 {IOObjectRelease(node)}
        let accepted=Self.classify(names:names)
        cache[id]=accepted
        return accepted
    }
    static func scaledPoint(input:CGPoint,previous:CGPoint,multiplier:Double)->CGPoint {
        CGPoint(x:previous.x+(input.x-previous.x)*multiplier,y:previous.y+(input.y-previous.y)*multiplier)
    }
    func constrain(_ point:CGPoint)->CGPoint {
        var ids=[CGDirectDisplayID](repeating:0,count:32);var count:UInt32=0
        guard CGGetActiveDisplayList(32,&ids,&count) == .success else {return point}
        let bounds=ids.prefix(Int(count)).map {CGDisplayBounds($0)}
        if bounds.contains(where:{$0.contains(point)}) {return point}
        return bounds.map {r in CGPoint(x:max(r.minX,min(r.maxX-1,point.x)),y:max(r.minY,min(r.maxY-1,point.y)))}.min {a,b in hypot(a.x-point.x,a.y-point.y)<hypot(b.x-point.x,b.y-point.y)} ?? point
    }
    func process(_ event:CGEvent,enabled:Bool) {
        if Date().timeIntervalSince(RawMagicMouse.shared.lastMovement) < 0.2 {
            previous = nil
            status = RawMagicMouse.shared.status
            return
        }
        let id=sender(event)
        guard enabled,multiplier>1,identifiedMouse(id) else {
            previous=nil
            status = multiplier == 1 ? "Normal mouse speed (1×). Trackpad unchanged." : "Trackpad or unidentified input — speed unchanged."
            return
        }
        let now=event.timestamp
        let input=event.location
        let delta = CGPoint(x: CGFloat(event.getIntegerValueField(.mouseEventDeltaX)), y: CGFloat(event.getIntegerValueField(.mouseEventDeltaY)))
        guard clickGuard.permits(delta, now: ProcessInfo.processInfo.systemUptime) else {
            previous = nil
            return
        }
        defer {lastTime=now;previousSender=id}
        guard let prior=previous,previousSender==id,now>=lastTime,now-lastTime<250_000_000 else {previous=input;status="Mouse identified. Move to apply speed boost.";return}
        // Ignore cursor teleports (e.g. another app repositioning the pointer).
        guard hypot(input.x-prior.x,input.y-prior.y)<500 else {previous=input;return}
        let next=constrain(Self.scaledPoint(input:input,previous:prior,multiplier:multiplier))
        guard CGWarpMouseCursorPosition(next) == .success else {previous=input;status="macOS rejected cursor movement. Check Accessibility permission.";return}
        event.location=next
        previous=next
        status=String(format:"Mouse speed: %.2f× · Trackpads excluded",multiplier)
    }
}

final class RawMagicMouse {
    static let shared = RawMagicMouse()
    private var clickGuard = ClickMotionGuard()
    func noteClick() {
        clickGuard.clicked(now: ProcessInfo.processInfo.systemUptime, interval: NSEvent.doubleClickInterval)
    }
    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private var devices: [IOHIDDevice] = []
    private var buffers: [UnsafeMutablePointer<UInt8>] = []
    private var started = false
    var enabled = true
    private(set) var lastMovement = Date.distantPast
    var status = "Raw mouse input: waiting for device."
    static func delta(_ bytes: [UInt8]) -> CGPoint? {
        guard bytes.count >= 8, bytes[0] == 0x12,
              bytes.count == 8 || (bytes.count >= 14 && (bytes.count - 14) % 8 == 0) else { return nil }
        let x = Int16(bitPattern: UInt16(bytes[2]) | UInt16(bytes[3]) << 8)
        let y = Int16(bitPattern: UInt16(bytes[4]) | UInt16(bytes[5]) << 8)
        guard abs(Int(x)) < 4096, abs(Int(y)) < 4096 else { return nil }
        return CGPoint(x:Int(x),y:Int(y))
    }
    func start() {
        guard !started else { return }
        started = true
        IOHIDManagerSetDeviceMatching(manager, [kIOHIDProductKey: "Magic Mouse"] as CFDictionary)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else {return}
            Unmanaged<RawMagicMouse>.fromOpaque(context).takeUnretainedValue().attach(device)
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        _ = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }
    private func attach(_ device:IOHIDDevice) {
        guard !devices.contains(where:{CFEqual($0,device)}),
              (IOHIDDeviceGetProperty(device,kIOHIDProductKey as CFString) as? String) == "Magic Mouse",
              (IOHIDDeviceGetProperty(device,kIOHIDProductIDKey as CFString) as? NSNumber)?.intValue == 803,
              let size = (IOHIDDeviceGetProperty(device,kIOHIDMaxInputReportSizeKey as CFString) as? NSNumber)?.intValue,
              (14...4096).contains(size) else {return}
        let result=IOHIDDeviceOpen(device,IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            let code = String(format: "0x%08X", UInt32(bitPattern: result))
            if !CGPreflightListenEventAccess() {
                status = "Input Monitoring not granted to this running build. Device error: " + code
            } else if result == kIOReturnExclusiveAccess {
                status = "Input Monitoring granted. Mouse interface is exclusively held by another client (" + code + ")."
            } else {
                status = "Input Monitoring granted. macOS could not open the mouse interface: " + code + "."
            }
            return
        }
        let buffer=UnsafeMutablePointer<UInt8>.allocate(capacity:size)
        buffers.append(buffer);devices.append(device)
        IOHIDDeviceRegisterInputReportCallback(device,buffer,size,{context,result,_,_,_,report,length in
            guard result==kIOReturnSuccess,let context,length>0 else {return}
            let owner=Unmanaged<RawMagicMouse>.fromOpaque(context).takeUnretainedValue()
            owner.receive(Array(UnsafeBufferPointer(start:report,count:length)))
        },Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceScheduleWithRunLoop(device,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
        status="Mouse report reader ready. Move Magic Mouse to check input."
    }
    private func receive(_ bytes:[UInt8]) {
        guard let delta=Self.delta(bytes) else {return}
        guard delta != .zero else {return}
        lastMovement=Date()
        let gain=MouseSpeed.shared.multiplier
        status="Magic Mouse movement received."
        guard enabled,gain>1,AXIsProcessTrusted() else {return}
        // Add motion sourced only from the physical Magic Mouse report. No
        // trackpad event, timestamp guess, or unidentified cursor event is used.
        let generation = clickGuard.generation
        DispatchQueue.main.async { [weak self] in
            guard let self,self.enabled,MouseSpeed.shared.multiplier>1 else {return}
            // Discard queued pre-click motion rather than applying it after a click.
            guard generation == self.clickGuard.generation,
                  self.clickGuard.permits(delta, now: ProcessInfo.processInfo.systemUptime),
                  let cursor=CGEvent(source:nil)?.location else {return}
            // Spread v2.7.4 levels 1...5 across UI levels 1...10.
            let legacyLevel = 1 + (MouseSpeed.shared.multiplier - 1) * (4.0 / 9.0)
            let factor = (legacyLevel - 1) * 4
            let point=MouseSpeed.shared.constrain(CGPoint(x:cursor.x+delta.x*factor,y:cursor.y+delta.y*factor))
            if CGWarpMouseCursorPosition(point) == .success {self.status="Magic Mouse speed boost active. Trackpads unchanged."}
        }
    }
}
