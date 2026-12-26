import SwiftUI
import AppKit

struct MailStartView: View {
    @State private var draft = ""
    @State private var step = Step.prepare
    @State private var message = ""
    @State private var copyID: Int?
    @FocusState private var editing: Bool
    private var address: Address { Address(draft) }
    private let blue = Color(red: 0.11, green: 0.36, blue: 0.84)

    private func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        if board.setString(text, forType: .string) {
            copyID = board.changeCount
            message = "已复制 " + text
        } else { message = "复制失败，请选中地址后手动复制。" }
    }

    private func open(_ destination: String, signup: Bool = false) {
        guard let url = URL(string: destination), NSWorkspace.shared.open(url) else {
            message = "无法打开浏览器，请检查默认浏览器设置。"
            return
        }
        message = ""
        if signup { step = .opened }
    }

    private func title(_ number: String, _ text: String) -> some View {
        HStack(spacing: 9) {
            Text(number).font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(blue).frame(width: 23, height: 23)
                .background(blue.opacity(0.12), in: Circle())
            Text(text).font(.headline)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: "paperplane.fill").font(.system(size: 25))
                    .foregroundStyle(.white).frame(width: 52, height: 52)
                    .background(LinearGradient(colors: [.cyan, blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text("MailStart").font(.system(size: 24, weight: .bold, design: .rounded))
                    Text("Outlook 个人邮箱注册助手").foregroundStyle(.secondary)
                }
                Spacer()
                Text(step.label).font(.callout.bold()).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.quaternary, in: Capsule())
            }
            VStack(alignment: .leading, spacing: 12) {
                title("1", "选一个邮箱名")
                HStack {
                    TextField("例如 lin.feng", text: $draft).focused($editing)
                        .textFieldStyle(.roundedBorder).controlSize(.large)
                        .autocorrectionDisabled().disabled(step == .done)
                        .onChange(of: draft) { _, _ in step = .prepare; message = "" }
                    Text(draft.contains("@") ? "" : "@outlook.com").font(.system(.body, design: .monospaced)).foregroundStyle(.secondary)
                }
                Text(address.hint ?? address.email).lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled).foregroundStyle(address.hint == nil ? .primary : .secondary)
                HStack {
                    Button("复制邮箱名") { copy(address.name) }
                    Button("复制完整地址") { copy(address.email) }
                    Spacer()
                    Text("能否使用以微软页面为准").font(.caption).foregroundStyle(.secondary)
                }.disabled(address.hint != nil)
                Divider().padding(.vertical, 3)
                title("2", "在微软官网完成注册")
                Text("在浏览器里选择获取新邮箱，填入邮箱名。密码、个人资料和验证码只在微软官网填写。")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    if step != .done {
                        Button { open("https://signup.live.com/signup", signup: true) } label: {
                            Label("打开微软注册页", systemImage: "arrow.up.right.square")
                        }.buttonStyle(.borderedProminent).tint(blue).controlSize(.large)
                        Button("我已完成注册") { step = .done; message = "请登录 Outlook 检查能否收发邮件。" }
                            .disabled(step != .opened)
                    } else {
                        Button("撤销完成标记") { step = .opened; message = "" }
                    }
                    Spacer()
                    Button("登录 Outlook ↗") { open("https://www.microsoft.com/zh-cn/microsoft-365/outlook/log-in") }
                }.frame(height: 34)
            }.padding(20).background(.background, in: RoundedRectangle(cornerRadius: 16))
            HStack {
                Text(message.isEmpty ? "进度只保留到退出。复制的内容会留在系统剪贴板。" : message)
                    .lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
                Spacer()
                Button("清空") {
                    if let id = copyID, NSPasteboard.general.changeCount == id { NSPasteboard.general.clearContents() }
                    copyID = nil
                    draft = ""
                    step = .prepare
                    message = ""
                    editing = true
                }.help("清空本次记录。如果剪贴板仍是本工具复制的内容，也会一并清空。")
            }
        }.padding(24).frame(width: 560).background(Color(nsColor: .windowBackgroundColor))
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
