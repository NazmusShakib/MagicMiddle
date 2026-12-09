import Foundation
import IOKit

enum MouseBattery {
    static func percentage() -> Int? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleDeviceManagementHIDEventService"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var readings: [Int] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            let product = IORegistryEntryCreateCFProperty(service, "Product" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
            guard product?.localizedCaseInsensitiveContains("Magic Mouse") == true,
                  let number = IORegistryEntryCreateCFProperty(service, "BatteryPercent" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSNumber,
                  (0...100).contains(number.intValue) else { continue }
            readings.append(number.intValue)
        }
        // Do not silently attribute one mouse's charge to another when multiple are connected.
        return readings.count == 1 ? readings[0] : nil
    }
}
