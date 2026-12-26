import Foundation
import CryptoKit
import CommonCrypto

enum Status: String, Codable, CaseIterable {
    case pending = "待处理", success = "成功", failed = "失败"
}
struct Entry: Identifiable, Codable, Equatable {
    var id = UUID()
    var email: String
    var password = ""
    var first = ""
    var last = ""
    var year = ""
    var pin = ""
    var status = Status.pending
    var details: String {
        "邮箱: \(email)\n密码: \(password)\n名字: \(first)\n姓氏: \(last)\n出生年: \(year)\nPIN码: \(pin)"
    }
    static func random(_ chars: String, _ length: Int) -> String {
        let pool = Array(chars)
        return String((0..<length).map { _ in pool.randomElement()! })
    }
    static func newPassword(_ size: Int) -> String {
        let groups = ["abcdefghijkmnopqrstuvwxyz", "ABCDEFGHJKLMNPQRSTUVWXYZ", "23456789", "!#$%+?@_"]
        let required = groups.map { random($0, 1) }.joined()
        return String((required + random(groups.joined(), max(0, size - 4))).shuffled())
    }
    static func newPIN() -> String { random("0123456789", 6) }
}

struct Book: Codable, Equatable {
    var entries: [Entry] = []
    var selected: UUID?
    var count = 10
    var length = 8
    var passwordLength = 16
    var browser = ""
    var cardURL = ""
    var redeemURL = ""
    var index: Int? { entries.firstIndex { $0.id == selected } }

    mutating func move(_ offset: Int) {
        guard let i = index, entries.indices.contains(i + offset) else { return }
        selected = entries[i + offset].id
    }
    mutating func mark(_ status: Status) {
        guard let i = index else { return }
        entries[i].status = status
        if status != .pending { move(1) }
    }
    mutating func generate() {
        let start = entries.count
        var used = Set(entries.map { $0.email.lowercased() })
        let letters = "abcdefghijklmnopqrstuvwxyz"
        while entries.count - start < count {
            let name = Entry.random(letters, 1) + Entry.random(letters + "0123456789", length - 1)
            let email = name + "@outlook.com"
            if used.insert(email).inserted {
                entries.append(Entry(email: email, password: Entry.newPassword(passwordLength), pin: Entry.newPIN()))
            }
        }
        selected = entries[start].id
    }
    mutating func merge(_ rows: [Entry]) -> Int {
        var seen = Set(entries.map { $0.email.lowercased() })
        let start = entries.count
        for var row in rows {
            let address = Address(row.email)
            guard row.email.lowercased().hasSuffix("@outlook.com"), address.hint == nil,
                  seen.insert(address.email).inserted else { continue }
            row.email = address.email
            row.id = UUID()
            entries.append(row)
        }
        if start != entries.count { selected = entries[start].id }
        return entries.count - start
    }

    static func parse(_ data: Data, json: Bool) throws -> [Entry] {
        if json {
            let obj = try JSONSerialization.jsonObject(with: data)
            guard let list = (obj as? [String: Any])?["generated_accounts"] as? [[String: Any]] ?? obj as? [[String: Any]] else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return list.compactMap { row in
                guard let email = row["email"] as? String else { return nil }
                let birth = row["birthday"] as? [String: Any]
                let year = birth?["year"] ?? row["year"]
                let state: Status = row["status"] as? String == "success" ? .success :
                    (row["status"] as? String == "fail" ? .failed : .pending)
                return Entry(email: email, password: row["password"] as? String ?? "",
                             first: row["first_name"] as? String ?? "", last: row["last_name"] as? String ?? "",
                             year: year.map { String(describing: $0) } ?? "", pin: row["pin"] as? String ?? "", status: state)
            }
        }
        guard let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
        var result = [Entry]()
        var current: Entry?
        for line in text.split(whereSeparator: { $0.isNewline }).map(String.init) {
            let pair = line.split(maxSplits: 1, omittingEmptySubsequences: false, whereSeparator: { $0 == ":" || $0 == "：" })
            if pair.count == 2 && ["邮箱","密码","名字","姓氏","出生年","PIN码"].contains(String(pair[0])) {
                let value = String(pair[1].dropFirst(pair[1].first == " " ? 1 : 0))
                switch pair[0] {
                case "邮箱":
                    if let row = current { result.append(row) }
                    current = Entry(email: value)
                case "密码": current?.password = value
                case "名字": current?.first = value
                case "姓氏": current?.last = value
                case "出生年": current?.year = value
                default: current?.pin = value
                }
            } else if let range = line.range(of: "@outlook.com--", options: .caseInsensitive) {
                result.append(Entry(email: String(line[..<range.upperBound].dropLast(2)), password: String(line[range.upperBound...])))
            } else if line.lowercased().hasSuffix("@outlook.com") {
                result.append(Entry(email: line))
            }
        }
        if let row = current { result.append(row) }
        return result
    }
}

struct Vault {
    static let header = Data("MailStart1".utf8)
    let salt: Data
    let key: SymmetricKey
    init(passphrase: String, file: Data? = nil) throws {
        if let data = file {
            guard data.starts(with: Self.header), data.count >= Self.header.count + 16 + 28 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            salt = Data(data.dropFirst(Self.header.count).prefix(16))
        } else {
            salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        }
        let bytes = [UInt8](salt)
        var derived = [UInt8](repeating: 0, count: 32)
        let rc = passphrase.withCString { ptr in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), ptr, passphrase.utf8.count,
                                 bytes, bytes.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000, &derived, 32)
        }
        guard rc == kCCSuccess else { throw CocoaError(.fileReadUnknown) }
        key = SymmetricKey(data: derived)
    }
    func seal(_ book: Book) throws -> Data {
        let box = try AES.GCM.seal(JSONEncoder().encode(book), using: key)
        return Self.header + salt + box.combined!
    }
    func read(_ data: Data) throws -> Book {
        let box = try AES.GCM.SealedBox(combined: data.dropFirst(Self.header.count + 16))
        let book = try JSONDecoder().decode(Book.self, from: AES.GCM.open(box, using: key))
        guard (1...1000).contains(book.count), (5...20).contains(book.length), (8...32).contains(book.passwordLength) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return book
    }
}
