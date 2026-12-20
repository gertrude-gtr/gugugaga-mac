import AppKit
import UniformTypeIdentifiers

extension Companion {
  private var petType: UTType { UTType(filenameExtension: "pet") ?? .data }

  func petChoice(_ title: String, source: String, checked: Bool = false,
                 action: @escaping () -> Void) -> NSMenuItem {
    let item = MenuCommand(source + " · " + title, checked: checked, action)
    let symbol: String
    switch source {
    case "内置": symbol = "house"
    case "官方签名": symbol = "checkmark.seal.fill"
    case "待核对": symbol = "exclamationmark.triangle"
    default: symbol = "person.2"
    }
    item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: source)
    return item
  }

  func application(_ application: NSApplication, open urls: [URL]) {
    guard let file = urls.first, !testing else { return }
    if started { confirmImport(file) } else { pendingImport = file }
  }

  private func choosePackage() {
    let picker = NSOpenPanel()
    picker.title = "导入 PetForge 角色包"
    picker.prompt = "查看角色"
    picker.allowedContentTypes = [petType]
    picker.allowsMultipleSelection = false
    picker.canChooseDirectories = false
    NSApp.activate(ignoringOtherApps: true)
    if picker.runModal() == .OK, let file = picker.url { confirmImport(file) }
  }

  func confirmImport(_ url: URL) {
    cancelPointerPlay()
    do {
      guard url.isFileURL, url.pathExtension.lowercased() == "pet" else {
        throw PackError("请选取本地 .pet 文件。")
      }
      let pack = try PetPackage(contentsOf: url)
      try library.checkReplacement(pack)
      let m = pack.manifest
      let old = library.names[m.id]
      let alert = NSAlert()
      alert.icon = Atlas(package: pack, pixelHeight: 64).icon(width: 64)
      alert.messageText = old.map { "更新「\($0)」为「\(m.name)」？" } ?? "让「\(m.name)」住进桌面？"
      let note =
        old == nil
        ? "将复制角色包到此 Mac，并切换到新桌宠。"
        : "ID 相同。更新将替换原图和动作，保留这只桌宠的记忆和本地录音。"
      alert.informativeText = [
        pack.isOfficial ? "官方签名 · 已通过咕咕嘎嘎项目公钥验证" : "社区作品 · 未经项目签名，作者和授权由制作者填写",
        "作者 · \(m.author)　　\(m.clips.count) 组动作", "ID · \(m.id)",
        pack.voice == nil ? "无内置声音" : "含一段音效，跟随播放音效开关",
        "包内授权说明 · \(m.license)", "", note,
      ].joined(separator: "\n")
      alert.addButton(withTitle: old == nil ? "导入并切换" : "确认更新")
      let cancel = alert.addButton(withTitle: "取消")
      cancel.keyEquivalent = "\u{1b}"
      if old != nil { alert.buttons[0].keyEquivalent = "" }
      NSApp.activate(ignoringOtherApps: true)
      guard alert.runModal() == .alertFirstButtonReturn else { return }
      try install(pack, replacing: old != nil)
    } catch { NSAlert(error: error).runModal() }
  }

  func install(_ package: PetPackage, replacing: Bool) throws {
    try library.install(package, replacing: replacing)
    switchPet(to: .imported(package.manifest), package: package)
  }

  private func exportPackage() {
    guard let pack = view.atlas.package else { return }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [petType]
    panel.nameFieldStringValue = pack.manifest.id + ".pet"
    panel.title = "导出角色包"
    panel.message = (pack.isOfficial ? "保留官方签名。" : "导出社区作品。")
      + "包含角色信息、图集、动作及包内原声，不含本机记忆和另选录音。请按素材授权范围分享。"
    NSApp.activate(ignoringOtherApps: true)
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do { try pack.encoded().write(to: url, options: .atomic) } catch { NSAlert(error: error).runModal() }
  }

  func uninstall(_ id: String) throws {
    try library.remove(id)
    if pet.kind.manifest?.id == id { switchPet(to: .baby) }
  }

  private func confirmRemoval(_ id: String, name: String) {
    let alert = NSAlert()
    alert.messageText = "从此 Mac 移除「\(name)」？"
    alert.informativeText = "移除本机已安装的角色包副本。原始文件、独立记忆和本地录音保留。移除当前角色会切回宝宝。"
    alert.addButton(withTitle: "取消")
    alert.addButton(withTitle: "移除")
    guard alert.runModal() == .alertSecondButtonReturn else { return }
    do { try uninstall(id) } catch { NSAlert(error: error).runModal() }
  }

  func addPackages(to menu: NSMenu) {
    let names = library.names
    let titles = PetKind.builtIns.map(\.name) + Array(names.values)
      + ["导入角色包…", "导出当前角色包…", "移除角色包"]
    let counts = Dictionary(grouping: titles, by: { $0 }).mapValues(\.count)
    let removal = NSMenuItem(title: "移除角色包", action: nil, keyEquivalent: "")
    let choices = NSMenu()
    for id in names.keys.sorted() {
      let name = names[id]!
      let title = counts[name] == 1 ? name : name + "  ·  " + id
      let source = library.originLabel(id, name: name)
      menu.addItem(
        petChoice(title, source: source, checked: pet.kind.manifest?.id == id) { [unowned self] in
          guard pet.kind.manifest?.id != id else { return }
          do {
            let package = try library.load(id)
            switchPet(to: .imported(package.manifest), package: package)
          } catch { NSAlert(error: error).runModal() }
        })
      choices.addItem(petChoice(title, source: source) { [unowned self] in confirmRemoval(id, name: name) })
    }
    menu.addItem(.separator())
    menu.addItem(MenuCommand("导入角色包…") { [unowned self] in choosePackage() })
    if pet.kind.manifest != nil {
      menu.addItem(MenuCommand("导出当前角色包…") { [unowned self] in exportPackage() })
    }
    if !names.isEmpty {
      removal.submenu = choices
      menu.addItem(removal)
    }
  }
}
