import AppKit

struct Desktop {
  var windows: [Ledge] = []
  var fullscreen = false

  // CG window geometry uses a top-left origin on the primary screen.
  static func cocoaRect(_ box: CGRect, primaryTop: CGFloat) -> CGRect {
    CGRect(x: box.minX, y: primaryTop - box.maxY, width: box.width, height: box.height)
  }
  static func scan(on screen: NSScreen, testWindow: Int?) -> Desktop {
    guard
      let rows = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [NSDictionary]
    else { return Desktop() }
    let top = NSScreen.screens.first?.frame.maxY ?? screen.frame.maxY
    var desktop = Desktop()
    let ownPID = Int(ProcessInfo.processInfo.processIdentifier)
    for row in rows {
      guard row[kCGWindowLayer as String] as? Int == 0,
        let id = row[kCGWindowNumber as String] as? Int,
        let pid = row[kCGWindowOwnerPID as String] as? Int,
        pid != ownPID || id == testWindow,
        let coords = row[kCGWindowBounds as String] as? [String: CGFloat],
        let rect = CGRect(dictionaryRepresentation: coords as CFDictionary),
        rect.width >= 150, rect.height >= 96,
        (row[kCGWindowAlpha as String] as? Double ?? 1) > 0.2
      else { continue }
      // Our own exercise window has exact AppKit geometry. The window server
      // can report rounded presentation bounds while a position change settles.
      let owned = pid == ownPID && id == testWindow ? NSApp.window(withWindowNumber: id) : nil
      let box = owned?.frame ?? cocoaRect(rect, primaryTop: top)
      guard box.intersection(screen.frame).width > 110 else { continue }
      desktop.fullscreen = box.contains(screen.frame.insetBy(dx: 1, dy: 1))
      desktop.windows.append(Ledge(id: id, box: box))
      break  // Only the front window on this display can be used.
    }
    return desktop
  }
}

final class DemoWindow: NSWindow {
  init(area: CGRect, h: CGFloat, icon: NSImage) {
    let width = min(490, area.width * 0.5)
    let height = max(100, min(area.height * 0.42, area.height - h * 1.3 - 70))
    let rect = NSRect(x: area.midX - width / 2, y: area.minY + 48, width: width, height: height)
    super.init(
      contentRect: rect, styleMask: [.titled, .closable, .resizable, .miniaturizable],
      backing: .buffered, defer: false)
    title = "咕咕嘎嘎的小窗台"
    isReleasedWhenClosed = false
    minSize = NSSize(width: 220, height: 130)
    isMovableByWindowBackground = true
    let stack = NSStackView()
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 12
    stack.addArrangedSubview(NSImageView(image: icon))
    for (text, size) in [("等我爬上去！", 19.0), ("拖动窗口带我兜风，点我一下就跳下来。", 13.0)] {
      let label = NSTextField(labelWithString: text)
      label.font = .systemFont(ofSize: size, weight: size > 14 ? .semibold : .regular)
      label.textColor = size > 14 ? .labelColor : .secondaryLabelColor
      label.maximumNumberOfLines = 2
      label.lineBreakMode = .byWordWrapping
      label.alignment = .center
      stack.addArrangedSubview(label)
    }
    let view = contentView!
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      stack.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -18),
    ])
  }
}
