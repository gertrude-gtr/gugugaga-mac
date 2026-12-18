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
    load(2, [(.thief, 170, 3, 443, 775), (.phone, 699, 3, 526, 775)])
    load(3, [(.peek, 0, 0, 1254, 1254)])
    load(4, [(.hiding, 177, 2, 808, 1252)])
    load(6, [(.sitting, 994, 1, 421, 759)])
    load(
      7,
      [
        (.crouch, 1034, 69, 450, 707),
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
    load(12, [(.brace, 741, 544, 342, 514), (.knees, 1119, 558, 300, 501)])
    // Register the soles together. Keep all the face poses at the same scale.
    load(
      14,
      [
        (.calm, 60, 6, 272, 496), (.lid, 444, 6, 272, 496), (.blink, 828, 6, 272, 496),
        (.glance, 1212, 6, 272, 496),
        (.smirk, 60, 519, 272, 496), (.grin, 444, 519, 272, 496), (.pout, 828, 519, 272, 496),
        (.glare, 1212, 519, 272, 496),
      ])
    load(
      15,
      [
        (.plop, 10, 6, 368, 496), (.sock, 394, 6, 368, 496), (.unsure, 778, 6, 368, 496),
        (.misty, 1162, 6, 368, 496),
        (.sob, 10, 519, 368, 496), (.wail, 394, 519, 368, 496), (.rub, 778, 519, 368, 496),
        (.peekEye, 1162, 519, 368, 496),
      ])
    load(
      16,
      [
        (.rubHigh, 15, 24, 364, 480), (.wipe, 399, 24, 364, 480), (.relief, 783, 24, 364, 480),
        (.reachFoot, 1167, 24, 364, 480),
        (.shoeOn, 10, 529, 368, 486), (.pushUp, 394, 543, 362, 470), (.bow, 815, 509, 288, 497),
        (.looseShoe, 1157, 642, 337, 293),
      ])
    load(
      17,
      [
        (.hand, 62, 9, 272, 496), (.lip, 446, 9, 272, 496), (.nose, 828, 9, 272, 496),
        (.caught, 1208, 9, 272, 496),
        (.cheeks, 62, 522, 272, 496), (.cover, 444, 522, 272, 496), (.spy, 824, 522, 272, 496),
        (.tongue, 1167, 522, 360, 496),
      ])
    load(
      18,
      [
        (.surprised, 54, 8, 300, 496), (.dangle, 399, 6, 362, 496), (.airborne, 794, 9, 330, 443),
        (.impact, 1176, 80, 342, 414),
        (.twitch, 61, 516, 280, 502), (.inhale, 427, 516, 300, 502), (.achoo, 817, 516, 280, 502),
        (.sniff, 1197, 516, 280, 502),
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
  private var look: Look?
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
    guard let window, let look, window.frame.contains(p) else { return false }
    let body = atlas.bodyRect(look)
    if atlas[look.pose].contains(
      x: (p.x - body.minX) / body.width, y: (p.y - body.minY) / body.height,
      mirrored: look.flip)
    {
      return true
    }
    guard let shoe = look.shoe else { return false }
    let delta = CGPoint(x: p.x - shoe.center.x, y: p.y - shoe.center.y)
      .applying(CGAffineTransform(rotationAngle: -shoe.angle))
    let sprite = atlas[.looseShoe]
    return sprite.contains(
      x: 0.5 + delta.x / (shoe.height * sprite.aspect),
      y: 0.5 + delta.y / shoe.height, mirrored: look.flip)
  }
  func paint(_ next: Look, floor: CGFloat) {
    guard let window else { return }
    var adjusted = next
    adjusted.x = next.x.rounded()
    adjusted.y = next.y.rounded()
    if look == adjusted && window.frame.minY >= floor { return }
    let body = atlas.bodyRect(adjusted)
    var frame = body
    if let shoe = adjusted.shoe {
      // Include the spinning corners but leave transparent pixels click-through.
      let r = ceil(hypot(atlas[.looseShoe].aspect, 1) * shoe.height / 2)
      frame = frame.union(
        CGRect(x: shoe.center.x - r, y: shoe.center.y - r, width: 2 * r, height: 2 * r))
    }
    frame = frame.integral
    let bottom = max(floor, frame.minY)
    frame = CGRect(
      x: frame.minX, y: bottom, width: frame.width, height: max(1, frame.maxY - bottom))
    let repaint =
      look?.pose != adjusted.pose || look?.flip != adjusted.flip || look?.size != adjusted.size
      || look?.shoe != nil || adjusted.shoe != nil || frame.size != window.frame.size
      || body.minY < floor
    look = adjusted
    if window.frame != frame {
      if window.frame.size == frame.size {
        window.setFrameOrigin(frame.origin)
      } else {
        window.setFrame(frame, display: false)
      }
    }
    if repaint { needsDisplay = true }
  }
  override func draw(_ dirtyRect: NSRect) {
    guard let ctx = NSGraphicsContext.current?.cgContext, let window, let look else { return }
    ctx.clear(bounds)
    ctx.saveGState()
    ctx.translateBy(x: -window.frame.minX, y: -window.frame.minY)
    atlas.paint(look, in: ctx)
    ctx.restoreGState()
  }
}

extension Atlas {
  func bodyRect(_ look: Look) -> CGRect {
    let width = look.size * self[look.pose].aspect
    return CGRect(x: look.x - width / 2, y: look.y, width: width, height: look.size)
  }
  // Desktop and video rendering share the same coordinates and rotation pivot.
  func paint(_ look: Look, in ctx: CGContext) {
    func layer(_ key: Pose, _ rect: CGRect, angle: CGFloat = 0) {
      ctx.saveGState()
      ctx.interpolationQuality = .high
      ctx.translateBy(x: rect.midX, y: rect.midY)
      ctx.rotate(by: angle)
      if look.flip { ctx.scaleBy(x: -1, y: 1) }
      ctx.draw(
        self[key].bitmap,
        in: CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height))
      ctx.restoreGState()
    }
    layer(look.pose, bodyRect(look))
    if let shoe = look.shoe {
      let w = shoe.height * self[.looseShoe].aspect
      layer(
        .looseShoe,
        CGRect(
          x: shoe.center.x - w / 2, y: shoe.center.y - shoe.height / 2, width: w,
          height: shoe.height), angle: shoe.angle)
    }
  }
}
