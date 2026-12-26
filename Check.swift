import SwiftUI

@main
struct Check {
    @MainActor static func main() throws {
        for s in ["", " ", "x@other.com", "@outlook.com", "x@@outlook.com", "a b", ".x", "x.", "a..b", "a/b", "🎈", String(repeating: "a", count: 65)] {
            precondition(Address(s).hint != nil)
        }
        for s in ["lin.feng", "abc_19", "my-name", String(repeating: "a", count: 64)] {
            precondition(Address(s).hint == nil)
        }
        let full = Address("  Lin.Feng@OUTLOOK.COM\n")
        precondition(full.name == "lin.feng" && full.email == "lin.feng@outlook.com" && full.hint == nil)
        print("17 address checks passed")
        guard CommandLine.arguments.count == 2 else { return }
        let app = NSApplication.shared
        app.appearance = NSAppearance(named: .aqua)
        let view = NSHostingView(rootView: MailStartView())
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
