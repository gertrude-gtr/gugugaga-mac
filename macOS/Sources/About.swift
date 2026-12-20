import AppKit

extension Companion {
  func versionAlert(_ status: AppRelease.Status) -> NSAlert {
    let alert = NSAlert()
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "未知"
    alert.messageText = "咕咕嘎嘎  v\(version)"
    alert.informativeText = "本版本免费下载，无需激活码。\n欢迎本地非商业二创，请勿倒卖。"

    let symbol: String, detail: String, tint: NSColor
    switch status {
    case .verified:
      (symbol, tint) = ("checkmark.seal.fill", .systemGreen)
      detail = "程序和内置资源与项目签名一致。"
    case .unsigned:
      (symbol, tint) = ("info.circle.fill", .secondaryLabelColor)
      detail = "本地编译版也可以正常使用。如果是下载的副本，请核对来源。"
    case .invalid:
      (symbol, tint) = ("exclamationmark.triangle.fill", .systemOrange)
      detail = "签名或应用内容异常。请退出桌宠，从项目主页重新获取可信副本。"
    }

    let badge = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!)
    badge.contentTintColor = tint
    let title = NSTextField(labelWithString: status.rawValue)
    title.font = .systemFont(ofSize: 13, weight: .semibold)
    let heading = NSStackView(views: [badge, title])
    heading.spacing = 5
    let caption = NSTextField(wrappingLabelWithString: detail)
    caption.preferredMaxLayoutWidth = 246
    caption.font = .systemFont(ofSize: 12)
    caption.textColor = .secondaryLabelColor
    caption.alignment = .center
    let stack = NSStackView(views: [heading, caption])
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 6
    caption.widthAnchor.constraint(equalToConstant: 246).isActive = true
    stack.frame.size = stack.fittingSize
    alert.accessoryView = stack
    alert.addButton(withTitle: "好")
    alert.addButton(withTitle: "前往 GitHub")
    alert.addButton(withTitle: "验证详情…")
    return alert
  }

  func verificationDetails(_ status: AppRelease.Status) -> NSAlert {
    let alert = NSAlert()
    alert.messageText = status.rawValue
    alert.informativeText = """
      离线检查本机应用的程序、版本信息、内置图片、音频和许可文件。另行导入的角色包、录音和记忆不参与验证。

      项目使用 Ed25519 独立签名。此检查不代表 Apple 公证。核对下载的 DMG 或 ZIP 请使用项目主页提供的独立验证工具。

      项目公钥（Base64）
      \(AppRelease.publisher)

      github.com/gertrude-gtr/gugugaga-mac
      """
    alert.addButton(withTitle: "好")
    return alert
  }
}
