import Cocoa

enum MenuIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 22), flipped: false) { _ in
            NSColor.black.setStroke()
            let body = NSBezierPath(roundedRect: NSRect(x: 4.5, y: 1.5, width: 13, height: 19), xRadius: 6, yRadius: 6)
            body.lineWidth = 1.8
            body.stroke()
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 9.7, y: 12, width: 2.6, height: 5), xRadius: 1.3, yRadius: 1.3).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
