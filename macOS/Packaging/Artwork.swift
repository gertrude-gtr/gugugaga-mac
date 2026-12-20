// Installer background and documentation diagrams. Only the DMG uses the bundled character art.
import AppKit

@main enum Artwork {
  static let ink = color(0x493030), rose = color(0xe56870), brown = color(0x885745)
  static let icon = NSImage(contentsOfFile: "Packaging/Gugu.png")!
  static func color(_ value: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255, blue: CGFloat(value & 255) / 255, alpha: alpha)
  }

  static func render(_ size: NSSize, scale: Int, _ file: URL, draw: (CGContext) -> Void) throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
      pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
      isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    graphics.imageInterpolation = .high
    let ctx = graphics.cgContext
    ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    draw(ctx)
    NSGraphicsContext.restoreGraphicsState()
    rep.size = size
    try rep.representation(using: .png, properties: [:])!.write(to: file)
  }

  static func text(_ s: String, _ size: CGFloat, at x: CGFloat, _ y: CGFloat,
                   tone: NSColor = ink, weight: NSFont.Weight = .medium, spacing: CGFloat = 0) {
    let label = NSAttributedString(string: s, attributes: [
      .foregroundColor: tone, .font: NSFont.systemFont(ofSize: size, weight: weight), .kern: spacing,
    ])
    label.draw(at: NSPoint(x: x - label.size().width / 2, y: y - label.size().height / 2))
  }

  static func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ tint: NSColor) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: x, y: y + r))
    for (dx, dy) in [(1.0, 0.0), (0, -1), (-1, 0), (0, 1)] {
      path.curve(to: NSPoint(x: x + dx*r, y: y + dy*r),
        controlPoint1: NSPoint(x: x + 0.16*(dx-dy)*r, y: y + 0.16*(dy+dx)*r),
        controlPoint2: NSPoint(x: x + 0.16*(dx-dy)*r, y: y + 0.16*(dy+dx)*r))
    }
    tint.setFill()
    path.fill()
  }

  // Hand-drawn curl like a piglet's tail.
  static func arrow(_ ctx: CGContext, at x: CGFloat, _ y: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: x, y: y)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setLineWidth(4.8)
    ctx.setStrokeColor(rose.cgColor)
    ctx.move(to: CGPoint(x: -65, y: -1))
    ctx.addCurve(to: CGPoint(x: 5, y: -4), control1: CGPoint(x: -50, y: 19), control2: CGPoint(x: -9, y: 24))
    ctx.addCurve(to: CGPoint(x: -16, y: -9), control1: CGPoint(x: 20, y: -36), control2: CGPoint(x: -20, y: -27))
    ctx.addCurve(to: CGPoint(x: 61, y: 3), control1: CGPoint(x: -12, y: 14), control2: CGPoint(x: 24, y: 23))
    ctx.addLines(between: [CGPoint(x: 50, y: 19), CGPoint(x: 63, y: 2), CGPoint(x: 43, y: -6)])
    ctx.strokePath()
    ctx.restoreGState()
  }

  static func paper(_ w: CGFloat, _ h: CGFloat, bottom: CGFloat) {
    let rect = NSRect(x: 0, y: 0, width: w, height: h)
    NSGradient(starting: color(0xfff2d8), ending: color(0xfffbef))!.draw(in: rect, angle: 85)
    let hill = NSBezierPath()
    hill.move(to: .zero)
    hill.line(to: NSPoint(x: 0, y: bottom+34))
    hill.curve(to: NSPoint(x: w, y: bottom + 32),
      controlPoint1: NSPoint(x: w*0.3, y: bottom-14), controlPoint2: NSPoint(x: w*0.6, y: bottom-8))
    hill.line(to: NSPoint(x: w, y: 0))
    hill.close()
    color(0xffdcd1).setFill()
    hill.fill()
    NSGraphicsContext.saveGraphicsState()
    hill.addClip()
    color(0xffffff, 0.17).setFill()
    for i in stride(from: 0.0, through: w, by: 32) {
      NSRect(x: i, y: 0, width: 16, height: bottom+36).fill()
    }
    for i in stride(from: 0.0, through: bottom+35, by: 32) {
      NSRect(x: 0, y: i, width: w, height: 16).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
  }

  static func installer(_ ctx: CGContext, baby: Sprite, penguin: Sprite, version: String) {
    paper(680, 420, bottom: 86)
    text("咕咕嘎嘎", 38, at: 340, 359, weight: .heavy, spacing: 2)
    text("把我拖到右边的「应用程序」里", 16, at: 340, 314, tone: brown)
    for (x, y, r) in [(224.0,362.0,13.0), (241,377,6), (460,359,12), (442,344,6)] {
      star(x, y, r, color(r > 9 ? 0xf6ae32 : 0xf58d89))
    }
    arrow(ctx, at: 340, 216)
    func peek(_ sprite: Sprite, at x: CGFloat, height: CGFloat, y: CGFloat, tilt: CGFloat) {
      ctx.saveGState()
      ctx.translateBy(x: x, y: y)
      ctx.rotate(by: tilt)
      let w = height * sprite.aspect
      ctx.draw(sprite.bitmap, in: CGRect(x: -w/2, y: -height, width: w, height: height))
      ctx.restoreGState()
    }
    peek(baby, at: 92, height: 224, y: 133, tilt: -0.16)
    peek(penguin, at: 579, height: 211, y: 135, tilt: 0.16)
    text("装好后，从「应用程序」打开我", 15, at: 340, 59, weight: .semibold)
    text("v\(version)    ·    免费使用，请勿倒卖", 12, at: 340, 31, tone: brown)
  }

  // No screenshots of the user's desktop. The folder in this diagram is a simple vector.
  static func diagram(_ ctx: CGContext) {
    paper(680, 268, bottom: 20)
    icon.draw(in: NSRect(x: 112, y: 88, width: 144, height: 144))
    arrow(ctx, at: 340, 159)
    let back = NSBezierPath(roundedRect: NSRect(x: 430, y: 109, width: 132, height: 96), xRadius: 12, yRadius: 12)
    back.appendRoundedRect(NSRect(x: 430, y: 181, width: 59, height: 34), xRadius: 10, yRadius: 10)
    color(0x3487dd).setFill()
    back.fill()
    let front = NSBezierPath(roundedRect: NSRect(x: 430, y: 105, width: 132, height: 90), xRadius: 11, yRadius: 11)
    NSGradient(starting: color(0x67b7fc), ending: color(0xa4e4ff))!.draw(in: front, angle: 90)
    text("A", 48, at: 496, 150, tone: color(0x338fcd), weight: .bold)
    text("咕咕嘎嘎.app", 17, at: 184, 68, weight: .semibold)
    text("应用程序", 17, at: 496, 68, weight: .semibold)
  }

  static func main() throws {
    let args = CommandLine.arguments
    let dir = URL(fileURLWithPath: args[1], isDirectory: true)
    if args[2] == "--guide" {
      try render(NSSize(width: 680, height: 268), scale: 2, dir.appendingPathComponent("drag.png"), draw: diagram)
      return
    }
    let resources = URL(fileURLWithPath: args[2]).appendingPathComponent("Contents/Resources")
    let baby = Atlas(resources.appendingPathComponent("Art"), pixelHeight: 460)[.grin]
    let penguin = Atlas(resources.appendingPathComponent("Penguin"), pixelHeight: 440, kind: .penguin)[.wave]
    for scale in 1...2 {
      try render(NSSize(width: 680, height: 420), scale: scale, dir.appendingPathComponent("Install\(scale).png")) {
        installer($0, baby: baby, penguin: penguin, version: args[3])
      }
    }
  }
}
