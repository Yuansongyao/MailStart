import Foundation

struct Address {
    let name: String
    let hint: String?
    var email: String { name + "@outlook.com" }

    init(_ input: String) {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if text.hasSuffix("@outlook.com") { text.removeLast("@outlook.com".count) }
        name = text
        if text.isEmpty {
            hint = "输入邮箱名，也可以粘贴完整的 @outlook.com 地址。"
        } else if text.contains("@") {
            hint = "这里只支持 @outlook.com，请检查邮箱后缀。"
        } else if text.utf8.count > 64 {
            hint = "邮箱名过长，请缩短到 64 个字符以内。"
        } else if !text.utf8.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || [45,46,95].contains($0) }) {
            hint = "建议只用英文字母、数字、点、短横线或下划线。"
        } else if text.hasPrefix(".") || text.hasSuffix(".") || text.contains("..") {
            hint = "点不能放在开头或结尾，也不能连续使用。"
        } else {
            hint = nil
        }
    }
}

enum Step: Int {
    case prepare, opened, done
    var label: String { ["准备邮箱名", "等待手动确认", "已手动标记完成"][rawValue] }
}
