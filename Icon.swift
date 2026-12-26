import AppKit
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let side = CGFloat(size * scale)
        let data = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(side), pixelsHigh: Int(side), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: data)
        let context = NSGraphicsContext.current!.cgContext
        context.scaleBy(x: side / 100, y: side / 100)
        let tile = NSBezierPath(roundedRect: NSRect(x: 7, y: 7, width: 86, height: 86), xRadius: 21, yRadius: 21)
        NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.76, blue: 0.90, alpha: 1),
                   ending: NSColor(srgbRed: 0.12, green: 0.20, blue: 0.84, alpha: 1))!.draw(in: tile, angle: -60)
        let plane = NSBezierPath()
        plane.move(to: NSPoint(x: 19, y: 53))
        for (x, y) in [(79, 79), (57, 20), (45, 43), (67, 67), (40, 48)] {
            plane.line(to: NSPoint(x: x, y: y))
        }
        plane.close()
        NSColor.white.setFill()
        plane.fill()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try data.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
