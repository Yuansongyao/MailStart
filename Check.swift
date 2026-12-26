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
        var book = Book()
        book.count = 1000
        book.generate()
        precondition(Set(book.entries.map(\.email)).count == 1000 && book.index == 0)
        precondition(book.entries.allSatisfy { $0.password.count == 16 && $0.pin.count == 6 && Address($0.email).name.count == 8 })
        book.mark(.success)
        book.mark(.failed)
        precondition(book.index == 2 && book.entries[0].status == .success && book.entries[1].status == .failed)
        book.move(-1)
        precondition(book.index == 1)
        let json = #"{"generated_accounts":[{"email":"local.test@outlook.com","birthday":{"year":2000},"status":"success"}]}"#
        let lines = "A--B@outlook.com--example--value\r\n邮箱：demo@outlook.com\n密码: local:test\n名字: 示例\n出生年: 2001\nPIN码: 0001"
        let records = try Book.parse(Data(json.utf8), json: true) + Book.parse(Data(lines.utf8), json: false)
        precondition(records.count == 3 && records[0].year == "2000" && records[1].password == "example--value")
        precondition(records[2].first == "示例" && records[2].password == "local:test" && records[2].pin == "0001")
        let added = book.merge(records + records)
        precondition(added == 3 && book.index == 1000 && book.entries[1000].status == .success)
        let pass = UUID().uuidString
        let vault = try Vault(passphrase: pass)
        let encrypted = try vault.seal(book)
        precondition(encrypted.range(of: Data("example--value".utf8)) == nil)
        let restored = try Vault(passphrase: pass, file: encrypted).read(encrypted)
        precondition(restored == book)
        let wrong = try Vault(passphrase: UUID().uuidString, file: encrypted)
        precondition((try? wrong.read(encrypted)) == nil)
        var damaged = encrypted
        damaged[damaged.count - 1] ^= 1
        precondition((try? vault.read(damaged)) == nil)
        print("Generation, navigation, three import formats, deduplication and encrypted restore passed")
        guard CommandLine.arguments.count == 2 else { return }
        let app = NSApplication.shared
        app.appearance = NSAppearance(named: .aqua)
        var demo = Book()
        demo.entries = ["river.demo", "sky.demo", "pine.demo", "leaf.demo"].map { Entry(email: $0 + "@outlook.com") }
        demo.entries[0].status = .success
        demo.entries[1].status = .failed
        demo.selected = demo.entries[2].id
        let view = NSHostingView(rootView: MailStartView(preview: demo))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
