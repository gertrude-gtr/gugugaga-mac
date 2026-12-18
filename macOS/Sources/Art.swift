import AppKit
import ImageIO

struct Sprite {
  let bitmap: CGImage
  let w: Int
  let h: Int
  let alpha: [UInt8]
  var aspect: CGFloat { CGFloat(w) / CGFloat(h) }

  init(_ sheet: CGImage, _ rect: CGRect) {
    let part = sheet.cropping(to: rect)!
    w = part.width
    h = part.height
    let space = CGColorSpaceCreateDeviceRGB()
    let context = CGContext(
      data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(part, in: CGRect(x: 0, y: 0, width: w, height: h))
    let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
    // Low-opacity matte left by the sprite generator must not form a visible rectangle.
    for i in stride(from: 0, to: w * h * 4, by: 4) where bytes[i + 3] <= 21 {
      bytes[i] = 0
      bytes[i + 1] = 0
      bytes[i + 2] = 0
      bytes[i + 3] = 0
    }
    bitmap = context.makeImage()!
    alpha = stride(from: 3, to: w * h * 4, by: 4).map { bytes[$0] }
  }
  func contains(x: CGFloat, y: CGFloat, mirrored: Bool) -> Bool {
    guard x >= 0, x < 1, y >= 0, y < 1 else { return false }
    let col = min(w - 1, Int(x * CGFloat(w)))
    let row = h - 1 - min(h - 1, Int(y * CGFloat(h)))
    return alpha[row * w + (mirrored ? w - 1 - col : col)] > 50
  }
}
final class Atlas {
  let snout: CGImage
  func icon(width: CGFloat) -> NSImage {
    NSImage(
      cgImage: snout,
      size: NSSize(width: width, height: width * CGFloat(snout.height) / CGFloat(snout.width)))
  }
  private var sprites = [Pose: Sprite]()
  subscript(_ pose: Pose) -> Sprite { sprites[pose]! }
  init(_ dir: URL) {
    let files = try! FileManager.default.contentsOfDirectory(
      at: dir, includingPropertiesForKeys: nil)
    let iconURL = files.first { $0.lastPathComponent.hasPrefix("13-") }!
    snout = CGImageSourceCreateThumbnailAtIndex(
      CGImageSourceCreateWithURL(iconURL as CFURL, nil)!, 0,
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 256,
      ] as CFDictionary)!
    func load(_ n: Int, _ tiles: [(Pose, Int, Int, Int, Int)]) {
      let file = files.first { $0.lastPathComponent.hasPrefix(String(format: "%02d-", n)) }!
      let image = CGImageSourceCreateImageAtIndex(
        CGImageSourceCreateWithURL(file as CFURL, nil)!, 0, nil)!
      for (pose, x, y, w, h) in tiles {
        sprites[pose] = Sprite(image, CGRect(x: x, y: y, width: w, height: h))
      }
    }
    load(
      1,
      [
        (.grin, 33, 3, 450, 773), (.glance, 505, 3, 476, 773), (.nose, 1042, 3, 438, 773),
        (.glare, 1530, 3, 450, 773),
      ])
    load(2, [(.thief, 170, 3, 443, 775), (.phone, 699, 3, 526, 775)])
    load(3, [(.peek, 0, 0, 1254, 1254)])
    load(4, [(.hiding, 177, 2, 808, 1252)])
    load(6, [(.sitting, 994, 1, 421, 759), (.surprised, 1450, 1, 548, 718)])
    load(
      7,
      [
        (.calm, 43, 4, 450, 772), (.blink, 546, 4, 450, 772), (.crouch, 1034, 69, 450, 707),
        (.asleep, 1513, 48, 484, 730),
      ])

    // Each crop is registered to the face centre, with a small margin below the soles.
    load(
      8,
      [
        (.pigLook, 66, 2, 420, 768), (.pigChin, 556, 2, 420, 768),
        (.pigCheek, 1048, 2, 420, 768), (.pig, 1540, 2, 420, 768),
      ])
    let gait: [Pose] = [
      .stride1, .stride2, .stride3, .stride4, .stride5, .stride6, .stride7, .stride8,
    ]
    let centres = [185, 549, 913, 1278]
    load(
      9,
      gait.enumerated().map { i, pose in
        (pose, centres[i % 4] - 161, i < 4 ? 7 : 548, 322, 505)
      })
    load(
      10,
      [
        (.reach, 30, 7, 330, 522), (.bend, 378, 7, 330, 522), (.pull, 735, 7, 330, 522),
        (.stretch, 1091, 7, 330, 522),
        (.mantle, 28, 551, 330, 463), (.turn, 383, 551, 306, 445), (.swing, 753, 551, 306, 466),
        (.kick, 1122, 551, 306, 526),
      ])
    load(
      11,
      [
        (.dash1, 22, 0, 324, 502), (.dash2, 363, 0, 324, 502), (.dash3, 724, 0, 324, 502),
        (.stash, 1120, 38, 294, 464),
        (.slipper, 34, 508, 304, 558), (.inspect, 396, 508, 304, 558),
        (.speak, 756, 508, 304, 558), (.answer, 1124, 508, 304, 558),
      ])
    load(
      12,
      [
        (.lid, 42, 5, 300, 512), (.smirk, 403, 5, 300, 512), (.squint, 766, 5, 300, 512),
        (.pout, 1126, 5, 300, 512),
        (.hand, 42, 544, 300, 514), (.lip, 405, 544, 300, 514),
        (.brace, 741, 544, 342, 514), (.knees, 1119, 558, 300, 501),
      ])
    assert(sprites.count == Pose.allCases.count)
  }
}

final class PetPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}

final class PetView: NSView {
  var atlas: Atlas!
  var down: ((CGPoint) -> Void)?
  var drag: ((CGPoint) -> Void)?
  var up: ((CGPoint) -> Void)?
  var context: (() -> NSMenu)?
  private(set) var pose: Pose = .calm
  private(set) var flip = false
  private var yShift: CGFloat = 0
  private var lastHeight: CGFloat = 0
  override var isOpaque: Bool { false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) { down?(NSEvent.mouseLocation) }
  override func mouseDragged(with event: NSEvent) { drag?(NSEvent.mouseLocation) }
  override func mouseUp(with event: NSEvent) { up?(NSEvent.mouseLocation) }
  override func rightMouseDown(with event: NSEvent) {
    guard let menu = context?() else { return }
    NSMenu.popUpContextMenu(menu, with: event, for: self)
  }
  func containsScreenPoint(_ p: CGPoint) -> Bool {
    guard let w = window, w.frame.contains(p), lastHeight > 0 else { return false }
    return atlas[pose].contains(
      x: (p.x - w.frame.minX) / w.frame.width,
      y: (p.y - w.frame.minY - yShift) / lastHeight, mirrored: flip)
  }
  func paint(_ look: Look, floor: CGFloat) {
    let sprite = atlas[look.pose]
    let height = look.size.rounded()
    let width = (height * sprite.aspect).rounded()
    let y = look.y.rounded()
    let shift = min(0, y - floor)
    let rect = CGRect(
      x: (look.x - width / 2).rounded(), y: y - shift, width: width, height: max(1, height + shift))
    let dirty = pose != look.pose || flip != look.flip || shift != yShift || height != lastHeight
    pose = look.pose
    flip = look.flip
    yShift = shift
    lastHeight = height
    if let window, window.frame != rect {
      if window.frame.size == rect.size {
        window.setFrameOrigin(rect.origin)
      } else {
        window.setFrame(rect, display: false)
      }
    }
    if dirty { needsDisplay = true }
  }
  override func draw(_ dirtyRect: NSRect) {
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    ctx.clear(bounds)
    ctx.saveGState()
    if flip {
      ctx.translateBy(x: bounds.width, y: 0)
      ctx.scaleBy(x: -1, y: 1)
    }
    ctx.interpolationQuality = .high
    ctx.draw(
      atlas[pose].bitmap, in: CGRect(x: 0, y: yShift, width: bounds.width, height: lastHeight))
    ctx.restoreGState()
  }
}
