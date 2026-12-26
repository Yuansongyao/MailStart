import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct MailStartView: View {
    @State private var book = Book()
    @State private var vault: Vault?
    @State private var password = ""
    @State private var repeatPassword = ""
    @State private var unlocked = false
    @State private var message = ""
    @State private var saveFailed = false
    @State private var copyID: Int?
    @State private var reveal = false
    @State private var query = ""
    @State private var edit: Entry?
    @State private var confirmation: Action?
    @State private var links = false
    init() {}
    #if TEST
    init(preview: Book) {
        _unlocked = State(initialValue: true)
        _book = State(initialValue: preview)
    }
    #endif
    enum Action: String, Identifiable {
        case clear = "清空本地列表？"
        case remove = "删除这条记录？"
        case export = "导出含密码的明文文件？"
        case copy = "复制全部资料，包括密码和 PIN？"
        case lock = "放弃未保存的更改？"
        var id: String { rawValue }
    }
    private let file = URL.applicationSupportDirectory.appending(path: "MailStart/records.msbook")
    private var exists: Bool { FileManager.default.fileExists(atPath: file.path) }
    private var selected: Entry? { book.index.map { book.entries[$0] } }
    private var filtered: [Entry] {
        if query.isEmpty { return book.entries }
        return book.entries.filter { $0.email.localizedCaseInsensitiveContains(query) || $0.status.rawValue.contains(query) }
    }
    private func unlock() {
        do {
            let data = exists ? try Data(contentsOf: file) : nil
            let new = try Vault(passphrase: password, file: data)
            let restored = try data.map { try new.read($0) } ?? Book()
            if data == nil {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try new.seal(restored).write(to: file, options: .withoutOverwriting)
            }
            password = ""
            repeatPassword = ""
            vault = new
            book = restored
            unlocked = true
            message = ""
        } catch { message = "无法打开资料库。请检查主密码、文件和目录权限。原文件未改动。" }
    }
    private func save() {
        guard let vault else { return }
        do {
            try vault.seal(book).write(to: file, options: .atomic)
            saveFailed = false
        } catch { saveFailed = true }
    }
    private func lock() {
        clearCopy()
        vault = nil
        book = Book()
        unlocked = false
        saveFailed = false
        reveal = false
        edit = nil
        query = ""
        message = ""
        password = ""
        repeatPassword = ""
    }
    private func clearCopy() {
        if let id = copyID, NSPasteboard.general.changeCount == id { NSPasteboard.general.clearContents() }
        copyID = nil
    }
    private func copy(_ value: String) {
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(value, forType: .string) else { message = "复制失败。"; return }
        let id = board.changeCount
        copyID = id
        message = "已复制。30 秒后清除本次剪贴板内容。"
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
            if copyID == id { clearCopy(); message = "" }
        }
    }
    private func launch(_ link: String) {
        guard let url = secureURL(link) else { message = "请先设置有效的 HTTPS 网址。"; return }
        if book.browser.isEmpty {
            if !NSWorkspace.shared.open(url) { message = "请检查默认浏览器。" }
        } else {
            NSWorkspace.shared.open([url], withApplicationAt: URL(fileURLWithPath: book.browser),
                                    configuration: NSWorkspace.OpenConfiguration()) { _, error in
                if error != nil { DispatchQueue.main.async { message = "无法打开所选浏览器，请重新选择。" } }
            }
        }
    }
    private func chooseBrowser() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.message = "请选择你信任的浏览器"
        if panel.runModal() == .OK, let url = panel.url { book.browser = url.path }
    }
    private func importFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.plainText, .json]
        panel.message = "仅选择自己有权管理的 Outlook 记录。将合并到当前列表，同名保留原记录。"
        guard panel.runModal() == .OK else { return }
        var parsed = [Entry]()
        var failed = 0
        for url in panel.urls {
            do {
                let rows = try Book.parse(Data(contentsOf: url), json: url.pathExtension.lowercased() == "json")
                if rows.isEmpty { failed += 1 }
                parsed += rows
            } catch { failed += 1 }
        }
        query = ""
        let added = book.merge(parsed)
        message = "合并 \(added) 条，重复或无效 \(parsed.count - added) 条，无法识别 \(failed) 个文件。"
    }
    private func export(_ secrets: Bool) {
        let rows = book.entries.filter { $0.status == .success }
        guard !rows.isEmpty else { message = "请先标记成功记录。"; return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = secrets ? "邮箱及密码.txt" : "成功邮箱.txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let text = rows.map { secrets ? $0.email + "--" + $0.password : $0.email }.joined(separator: "\n") + "\n"
        do {
            try Data(text.utf8).write(to: url, options: .withoutOverwriting)
            message = "已导出 \(rows.count) 条成功记录。"
        } catch { message = "无法写入。请检查权限并选择新的文件名。" }
    }
    private var welcome: some View {
        VStack(alignment: .leading, spacing: 17) {
            Label("MailStart", systemImage: "paperplane.fill").font(.largeTitle.bold()).foregroundStyle(.blue)
            Text("Outlook 注册与账号管理").font(.title2.bold())
            Text("准备候选邮箱、合并旧记录、跟踪注册进度。注册和验证由你在微软官网完成。")
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            Text(exists ? "解锁本机资料库" : "创建本机加密资料库").font(.headline)
            SecureField("本工具的主密码，至少 10 个字符", text: $password)
            if !exists { SecureField("再输入一次主密码", text: $repeatPassword) }
            Text("主密码只用于本地加密，请勿使用邮箱密码。忘记后无法恢复。").font(.callout).foregroundStyle(.secondary)
            HStack {
                Button(exists ? "解锁" : "创建并进入", action: unlock).buttonStyle(.borderedProminent)
                    .disabled(password.count < 10 || (!exists && password != repeatPassword))
                Button("临时使用，不保存") { password = ""; repeatPassword = ""; message = ""; unlocked = true }
            }
            if !message.isEmpty { Text(message).foregroundStyle(.red) }
        }.controlSize(.large).padding(32).frame(width: 470)
    }
    private var controls: some View {
        HStack(spacing: 14) {
            Stepper("数量 \(book.count)", value: $book.count, in: 1...1000)
            Stepper("邮箱名 \(book.length) 位", value: $book.length, in: 5...20)
            Stepper("密码 \(book.passwordLength) 位", value: $book.passwordLength, in: 8...32)
            Button("生成候选") { query = ""; book.generate(); message = "已追加候选邮箱，还未注册。" }
                .buttonStyle(.borderedProminent)
            Button("手动添加") { edit = Entry(email: "") }
            Spacer()
            Menu(book.browser.isEmpty ? "默认浏览器" : URL(fileURLWithPath: book.browser).deletingPathExtension().lastPathComponent) {
                Button("选择浏览器…", action: chooseBrowser)
                Button("使用系统默认") { book.browser = "" }
            }.frame(width: 150)
        }.fixedSize(horizontal: false, vertical: true)
    }
    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("搜索邮箱或状态", text: $query).textFieldStyle(.roundedBorder)
            List(selection: $book.selected) {
                ForEach(filtered) { row in
                    HStack {
                        Text(row.email).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text(row.status.rawValue).font(.caption.bold())
                            .foregroundStyle(row.status == .success ? Color.green : row.status == .failed ? .orange : .secondary)
                    }.padding(.vertical, 5).tag(row.id)
                }
            }.listStyle(.inset).clipShape(RoundedRectangle(cornerRadius: 10))
            HStack {
                Text("共 \(book.entries.count)")
                ForEach(Status.allCases, id: \.self) { status in
                    Text("\(status.rawValue) \(book.entries.filter { $0.status == status }.count)")
                }
            }.font(.callout.monospacedDigit())
        }.frame(width: 320)
    }
    private func field(_ name: String, _ value: String, secret: Bool = false) -> some View {
        HStack {
            Text(name).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
            Text(value.isEmpty ? "未填写" : secret && !reveal ? "••••••••" : value)
                .font(.body.monospaced()).lineLimit(1).truncationMode(.middle)
            Spacer()
            Button("复制") { copy(value) }.disabled(value.isEmpty)
        }
    }
    @ViewBuilder private var detail: some View {
        if let row = selected, let i = book.index {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("当前资料").font(.headline)
                    Text("\(i + 1) / \(book.entries.count)").foregroundStyle(.secondary)
                    Spacer()
                    Button("上一条") { query = ""; book.move(-1) }.disabled(i == 0)
                    Button("下一条") { query = ""; book.move(1) }.disabled(i + 1 == book.entries.count)
                    Button("编辑") { edit = row }
                }
                Divider()
                field("邮箱", row.email)
                field("邮箱名", Address(row.email).name)
                field("密码", row.password, secret: true)
                field("名字", row.first)
                field("姓氏", row.last)
                field("出生年", row.year)
                field("PIN", row.pin, secret: true)
                HStack {
                    Toggle("显示密码和 PIN", isOn: $reveal)
                    Spacer()
                    Button("复制全部…") { confirmation = .copy }
                    Button("删除…") { confirmation = .remove }
                }
                Divider()
                HStack {
                    Button("标记成功") { mark(.success) }.buttonStyle(.borderedProminent).tint(.green)
                    Button("标记失败") { mark(.failed) }
                    Button("恢复待处理") { mark(.pending) }
                    Spacer()
                    Text(row.status.rawValue).bold()
                }
            }
        } else {
            ContentUnavailableView("选择或添加邮箱", systemImage: "tray", description: Text("可以生成候选地址，也可以合并自己的旧记录。\n候选地址能否注册，以微软官网为准。"))
        }
    }
    private func mark(_ state: Status) {
        query = ""
        book.mark(state)
        message = "已手动标记为“\(state.rawValue)”。"
    }
    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("MailStart", systemImage: "paperplane.fill").font(.title.bold()).foregroundStyle(.blue)
                Text("Outlook 注册与账号管理").foregroundStyle(.secondary)
                Spacer()
                Text(vault == nil ? "临时模式 · 退出不保存" : saveFailed ? "保存失败" : "本机加密 · 自动保存")
                    .foregroundStyle(vault == nil || saveFailed ? Color.orange : .secondary)
                Button(vault == nil ? "结束临时使用" : "锁定") {
                    if saveFailed || (vault == nil && !book.entries.isEmpty) { confirmation = .lock }
                    else { lock() }
                }
            }
            controls
            HStack(spacing: 16) {
                list
                detail.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
            }.frame(height: 395)
            HStack {
                Button("打开 Outlook 注册页 ↗") { launch("https://signup.live.com/signup") }.buttonStyle(.borderedProminent)
                Button("登录 Outlook ↗") { launch("https://www.microsoft.com/zh-cn/microsoft-365/outlook/log-in") }
                Button("打开 ChatGPT ↗") { launch("https://chatgpt.com/") }
                Menu("自定义入口") {
                    Button("虚拟卡 ↗") { launch(book.cardURL) }.disabled(secureURL(book.cardURL) == nil)
                    Button("卡密兑换 ↗") { launch(book.redeemURL) }.disabled(secureURL(book.redeemURL) == nil)
                    Button("设置网址…") { links = true }
                }.fixedSize()
                Spacer()
                Text("仅手动注册").foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Button("导入与合并…", action: importFiles)
                Menu("导出成功记录") {
                    Button("仅邮箱地址…") { export(false) }
                    Button("含明文密码…") { confirmation = .export }
                }.fixedSize()
                Button("打开保存目录") { NSWorkspace.shared.activateFileViewerSelecting([file]) }.disabled(vault == nil)
                Spacer()
                Button("清空列表…") { confirmation = .clear }.disabled(book.entries.isEmpty)
            }
            if saveFailed {
                HStack {
                    Text("保存失败，请勿退出。请检查磁盘空间和写入权限。").foregroundStyle(.red)
                    Button("重试保存", action: save)
                }
            } else {
                Text(message.isEmpty ? "候选地址不代表已有账号。个人资料请按真实情况填写，验证码只在官网输入。" : message)
                    .foregroundStyle(.secondary).lineLimit(1)
            }
        }.padding(20).frame(width: 890).background(Color(nsColor: .windowBackgroundColor))
    }
    var body: some View {
        Group {
            if unlocked { dashboard } else { welcome }
        }
        .onChange(of: book) { _, _ in if unlocked { save() } }
        .onChange(of: book.selected) { _, _ in reveal = false }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in clearCopy() }
        .sheet(item: $edit) { row in
            Editor(row: row, book: book) { value in
                if let i = book.entries.firstIndex(where: { $0.id == value.id }) { book.entries[i] = value }
                else { book.entries.append(value) }
                query = ""
                book.selected = value.id
                edit = nil
            }
        }
        .sheet(isPresented: $links) { Links(book: $book) }
        .alert(item: $confirmation) { action in
            Alert(title: Text(action.rawValue),
                  message: Text(action == .copy || action == .export ? "其他应用、剪贴板历史或同步服务可能读取明文。请自行妥善保管。" : "这项操作无法撤销。"),
                  primaryButton: .destructive(Text("确认")) {
                switch action {
                case .copy: if let row = selected { copy(row.details) }
                case .export: export(true)
                case .remove:
                    if let i = book.index {
                        book.entries.remove(at: i)
                        book.selected = book.entries.isEmpty ? nil : book.entries[min(i, book.entries.count - 1)].id
                        clearCopy()
                    }
                case .clear: book.entries = []; book.selected = nil; query = ""; clearCopy()
                case .lock: lock()
                }
            }, secondaryButton: .cancel(Text("取消")))
        }
    }
}

private func secureURL(_ text: String) -> URL? {
    guard let url = URL(string: text), url.scheme == "https", let host = url.host, !host.isEmpty,
          url.user == nil, url.password == nil else { return nil }
    return url
}

struct Links: View {
    @Binding var book: Book
    @Environment(\.dismiss) var dismiss
    @State private var card = ""
    @State private var redeem = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("自定义快捷入口").font(.headline)
            Text("只填写你信任的 HTTPS 地址，不要在网址中加入密码或卡密。留空可禁用。")
            TextField("虚拟卡网址", text: $card)
            TextField("卡密兑换网址", text: $redeem)
            HStack {
                Button("取消") { dismiss() }
                Button("保存") { book.cardURL = card; book.redeemURL = redeem; dismiss() }
                    .disabled((!card.isEmpty && secureURL(card) == nil) || (!redeem.isEmpty && secureURL(redeem) == nil))
            }
        }.padding(24).frame(width: 450)
        .onAppear { card = book.cardURL; redeem = book.redeemURL }
    }
}

struct Editor: View {
    @State var row: Entry
    let book: Book
    let commit: (Entry) -> Void
    @Environment(\.dismiss) var dismiss
    var body: some View {
        let address = Address(row.email)
        let duplicate = book.entries.contains { $0.id != row.id && $0.email == address.email }
        VStack(alignment: .leading, spacing: 16) {
            Text("邮箱资料").font(.title2.bold())
            Form {
                TextField("邮箱名或完整地址", text: $row.email)
                Text(address.hint ?? (duplicate ? "列表中已有该地址" : address.email)).foregroundStyle(.secondary)
                HStack {
                    SecureField("密码", text: $row.password)
                    Button("生成") { row.password = Entry.newPassword(book.passwordLength) }
                }
                TextField("名字", text: $row.first)
                TextField("姓氏", text: $row.last)
                TextField("出生年", text: $row.year)
                HStack {
                    SecureField("PIN", text: $row.pin)
                    Button("生成") { row.pin = Entry.newPIN() }
                }
            }
            Text("资料只用于个人记录，编辑这里不会更改微软账户。").foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存") {
                    row.email = address.email
                    commit(row)
                }.keyboardShortcut(.defaultAction).disabled(address.hint != nil || duplicate)
            }
        }.frame(width: 430).padding(24)
    }
}

#if !TEST
@main
struct MailStartApp: App {
    var body: some Scene {
        Window("MailStart", id: "main") { MailStartView() }
            .windowResizability(.contentSize)
            .commands { CommandGroup(replacing: .newItem) {} }
    }
}
#endif
