# MailStart · Mac 上的 Outlook 个人邮箱注册助手

想申请一个新的 `@outlook.com` 邮箱？MailStart 可以帮你检查邮箱名的常见格式问题、复制地址，再用默认浏览器打开微软官网，由你完成注册和验证。

**[下载 Mac 应用](https://github.com/Yuansongyao/MailStart/releases/download/v1.0.0/MailStart-1.0.0-macOS-arm64.zip)** · [版本说明](https://github.com/Yuansongyao/MailStart/releases/tag/v1.0.0) · 需要 Apple 芯片 Mac 和 macOS 14 或更新版本

<img src="Preview.png" width="560" alt="MailStart 主窗口，先填写邮箱名，再打开微软官网完成注册">

## 怎么使用

1. 解压后把 MailStart.app 拖到“应用程序”。本版使用本地签名，未经过 Apple 公证。如果 macOS 拦截，请保留系统安全设置，参考下方步骤从源码构建。
2. 输入邮箱名，例如 `lin.feng`，或粘贴完整的 Outlook 地址。
3. 如果微软页面已经显示了 `@outlook.com`，点“复制邮箱名”即可。需要填写完整邮箱时，点“复制完整地址”。
4. 点“打开微软注册页”，在浏览器中选择创建新邮箱，按微软提示填写资料并完成验证。邮箱名是否可用以微软页面为准。
5. 回到助手，点“我已完成注册”记录本次进度。这个标记由你控制。可以点“登录 Outlook”前往微软的登录入口检查新邮箱。

## 隐私和使用范围

- 只处理当前一个邮箱名。应用不会提交注册表单、查询账号是否存在或读取浏览器中的注册结果。
- 密码、验证码和个人资料请只在微软官网填写。应用不会将输入的邮箱名写入账号文件，也不会把它附在打开的链接中。
- 退出后进度清空。复制的内容可能保留在系统剪贴板、剪贴板历史或其他设备上。“清空”会清除本次输入，并在剪贴板内容仍由本工具写入时清空当前剪贴板。
- 这是独立开发的第三方工具，与微软没有隶属关系。Outlook 和 Microsoft 商标归其权利人所有。

## 从源码构建

在 Apple 芯片 Mac 上安装支持 Swift 5.9 或更新版本的 Xcode 命令行工具，进入项目目录执行以下命令。无需第三方依赖。

```sh
bash build.sh
open dist/MailStart.app
```

如果已经有同名应用，可运行 `bash build.sh 另一个输出目录`。构建脚本不会覆盖已有应用。

## 本地检查

```sh
tmp="$(mktemp -d)"
xcrun swiftc -D TEST -parse-as-library Address.swift MailStart.swift Check.swift -o "$tmp/check"
"$tmp/check"
```

检查覆盖空输入、长度、特殊字符、点号、后缀及完整邮箱的处理。加上图片输出路径可生成空白窗口预览。测试不会发起注册请求。
