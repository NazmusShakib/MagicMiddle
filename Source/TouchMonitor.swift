import Cocoa

// Private API reference: https://github.com/dalofeco/MagicMiddle
// Read only the first contact's state and X coordinate; do not assume an array stride.
private typealias ContactCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeRawPointer?, Int32, Double, Int32) -> Void
final class TouchMonitor {
    static let shared = TouchMonitor()
    private let lock = NSLock()
    private var active = false
    private var updated = Date.distantPast
    private var devices: [AnyObject] = []
    private var library: UnsafeMutableRawPointer?
    var available = false
    var centreActive: Bool {
        lock.lock(); defer { lock.unlock() }
        return active && Date().timeIntervalSince(updated) < 0.3
    }
    func update(_ raw: UnsafeRawPointer?, _ count: Int32) {
        var centre = false
        if count == 1, let raw = raw {
            let state = raw.load(fromByteOffset: 20, as: Int32.self)
            let x = raw.load(fromByteOffset: 32, as: Float.self)
            centre = (state == 3 || state == 4) && x.isFinite && (0.38...0.62).contains(x)
        }
        lock.lock(); active = centre; updated = Date(); lock.unlock()
    }
    func start() {
        guard devices.isEmpty else { return }
        library = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY)
        guard let library = library,
              let create = dlsym(library, "MTDeviceCreateList"),
              let register = dlsym(library, "MTRegisterContactFrameCallback"),
              let start = dlsym(library, "MTDeviceStart"),
              let builtin = dlsym(library, "MTDeviceIsBuiltIn") else { return }
        typealias Create = @convention(c) () -> Unmanaged<CFArray>?
        typealias Register = @convention(c) (AnyObject, ContactCallback) -> Void
        typealias Start = @convention(c) (AnyObject, Int32) -> Int32
        typealias Builtin = @convention(c) (AnyObject) -> Bool
        guard let list = unsafeBitCast(create, to: Create.self)()?.takeRetainedValue() as? [AnyObject] else { return }
        // Monitor one external touch device only, avoiding cross-device contact mixing.
        guard let device = list.first(where: { !unsafeBitCast(builtin, to: Builtin.self)($0) }) else { return }
        devices = [device]
        unsafeBitCast(register, to: Register.self)(device, { _, raw, count, _, _ in TouchMonitor.shared.update(raw, count) })
        _ = unsafeBitCast(start, to: Start.self)(device, 0)
        available = true
    }
}
