import AVFoundation
import AppKit
import CoreText

// A synthetic desktop, driven by the same motion and pose logic as the app.
// It never records display contents.
@main struct Preview {
  static func main() throws {
    let width = 960
    let height = 600
    let levels = CommandLine.arguments.contains("--levels")
    let pranks = levels || CommandLine.arguments.contains("--pranks")
    let penguin = !pranks && CommandLine.arguments.contains("--penguin")
    let kind: PetKind = penguin ? .penguin : .baby
    var atlas = Atlas(
      URL(fileURLWithPath: penguin ? "Penguin" : "../造型素材", isDirectory: true),
      pixelHeight: penguin ? 384 : nil, kind: kind)
    let mischief = !pranks && !penguin && CommandLine.arguments.contains("--mischief")
    let sneak = CommandLine.arguments.contains("--sneak")
    let floor = pranks || sneak ? 99 : (mischief ? 118 : 68)
    let area = CGRect(x: 0, y: floor, width: width, height: height - floor)
    var pet = Pet(bounds: area, size: penguin ? 247 : (mischief ? 306 : 293), kind: kind)
    pet.point.x = mischief ? 247 : 425
    if mischief { pet.memory.mischief = 0.82 }
    let url = URL(fileURLWithPath: CommandLine.arguments[1])
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: 4_600_000, AVVideoMaxKeyFrameIntervalKey: 60,
        ],
      ])
    let adapter = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
      ])
    writer.add(input)
    guard writer.startWriting() else { throw writer.error! }
    writer.startSession(atSourceTime: .zero)
    let space = CGColorSpaceCreateDeviceRGB()
    nonisolated func c(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
      CGColor(
        red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: a)
    }
    let sky = CGGradient(
      colorsSpace: space, colors: [c(0xa5c7ea), c(0xd8ebfa), c(0xffdfd0)] as CFArray,
      locations: [0, 0.64, 1])!
    func ease(_ f: Double) -> Double {
      let p = max(0, min(1, f))
      return p * p * (3 - 2 * p)
    }
    var lastHit = CGPoint.zero
    var tapFrame = penguin ? 519 : (mischief ? 235 : 1300)
    let length = sneak ? 1248 : levels ? 1560 : pranks ? 960 : (penguin ? 1590 : (mischief ? 438 : 1464))
    let scenes: [(at: Int, trick: Prank, size: CGFloat)] =
      levels
      ? [(0, .freeze, 240), (222, .folder, 282), (516, .wash, 248), (912, .flop, 232), (1200, .poop, 264)]
      : [(0, .rocket, 232), (270, .pointers, 270), (600, .twins, 275)]
    let taps =
      levels ? [412: 0, 736: 0, 766: 1, 798: 2, 1450: 0] : [404: 2, 437: 0, 468: 1, 501: 3, 798: 0]
    for i in 0..<length {
      while !input.isReadyForMoreMediaData {
        if let err = writer.error { throw err }
        Thread.sleep(forTimeInterval: 0.003)
      }
      try autoreleasepool {
        var px: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adapter.pixelBufferPool!, &px)
        let buffer = px!
        CVPixelBufferLockBaseAddress(buffer, [])
        let ctx = CGContext(
          data: CVPixelBufferGetBaseAddress(buffer)!, width: width, height: height,
          bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
            | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.drawLinearGradient(
          sky, start: CGPoint(x: 260, y: 600), end: CGPoint(x: 460, y: 0),
          options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        let t = Double(i) / 60
        var box = CGRect.zero
        let pointer: CGPoint
        func label(_ text: String, at y: CGFloat, size: CGFloat, weight: NSFont.Weight) {
          let line = CTLineCreateWithAttributedString(
            NSAttributedString(
              string: text,
              attributes: [
                .font: NSFont.systemFont(ofSize: size, weight: weight),
                .foregroundColor: NSColor(cgColor: c(0x3a3036))!,
              ]))
          ctx.textPosition = CGPoint(
            x: area.midX - CTLineGetTypographicBounds(line, nil, nil, nil) / 2, y: y)
          CTLineDraw(line, ctx)
        }
        if sneak {
          // Two tries with the same baby, then a fresh penguin. Replay pointer
          // input only. The ordinary plan controls all poses and outcomes.
          let chapter = i < 390 ? 0 : (i < 888 ? 1 : 2)
          let frame = i - [0, 390, 888][chapter]
          let time = Double(frame) / 60
          if frame == 0 {
            if chapter == 2 {
              atlas = Atlas(URL(fileURLWithPath: "Penguin"), pixelHeight: 384, kind: .penguin)
              pet = Pet(bounds: area, size: 250, kind: .penguin)
            } else if chapter == 0 {
              pet = Pet(bounds: area, size: 263)
            }
            pet.memory.habits.caution = 0.35
            pet.point.x = 314
            pet.suspendAttention()
            tapFrame = -100
          }
          let approach = ease((time - 1.34) / 0.34)
          let leave = ease((time - 2.15) / 0.34)
          let again = chapter == 0 ? ease((time - 3.17) / 0.34) : 0
          let k = chapter == 2 ? 0 : approach - leave + again
          pointer = CGPoint(x: 844 - 355 * k, y: 346 - 68 * k)
          pet.observePointer(pointer, elapsed: 1 / 60)
          if frame == 0 { pet.startSneak() }
          if frame == 114 && chapter < 2 {
            precondition(pet.plan?.phase == .innocent && pet.plan?.feignSleep == (chapter == 1))
          }
          if frame == 220 && chapter == 0 { precondition(pet.mode == .act(.busted)) }
          if frame == 342 && chapter == 1 { precondition(pet.mode == .act(.steal)) }
          if frame == 180 && chapter == 2 { precondition(pet.mode == .act(.snack)) }
          let top = [0xffeed9, 0xe4e5ff, 0xd3efff][chapter]
          let bottom = [0xfacdb9, 0xf6d8df, 0xe1f4e7][chapter]
          let wash = CGGradient(colorsSpace: space, colors: [c(top), c(bottom)] as CFArray,
            locations: [0, 1])!
          ctx.drawLinearGradient(wash, start: CGPoint(x: 0, y: 600), end: .zero, options: [])
          let caption: String
          if chapter == 0 {
            caption = time < 1.5 ? "她好像在打鼠标的主意" :
              (time < 3.32 ? "我一回头，她就站好了" : "再回头一次……抓到了！")
          } else if chapter == 1 {
            caption = time < 1.5 ? "怎么又来了？" :
              (time < 3.1 ? "这回学会装睡了" : (time < 5.5 ? "刚走就睁眼" : "喂！把鼠标还我！"))
          } else {
            caption = time < 2.4 ? "换企鹅来，她想偷什么？" : "……原来是小鱼干"
          }
          label(["01    /    第一次抓包", "02    /    还是这只宝宝", "03    /    嘎嘎企鹅"][chapter],
            at: 535, size: 20, weight: .semibold)
          label(caption, at: 479, size: 35, weight: .bold)
        } else if pranks {
          let scene = scenes.last(where: { $0.at <= i })!
          let trick = scene.trick
          let frame = i - scene.at
          if frame == 0 {
            let actor: PetKind
            switch trick {
            case .twins, .wash:
              let pack = try PetPackage(
                contentsOf: URL(fileURLWithPath: "../skills/pet-forge/examples/pip/Pip.pet"))
              actor = .imported(pack.manifest)
              atlas = Atlas(package: pack, pixelHeight: 384)
            case .pointers, .folder, .poop:
              actor = .penguin
              atlas = Atlas(URL(fileURLWithPath: "Penguin"), pixelHeight: 384, kind: actor)
            default:
              actor = .baby
              if i != 0 { atlas = Atlas(URL(fileURLWithPath: "../造型素材"), pixelHeight: 384) }
            }
            pet = Pet(bounds: area, size: scene.size, kind: actor)
            pet.level = trick.level
            pet.point.x = [.flop, .poop, .rocket].contains(trick) ? 350 : area.midX
            pet.playPrank(trick, hidingPlace: 1)
            tapFrame = -100
          }
          // Pick targets from the live scene and use the same mask as the desktop.
          if let id = taps[i] {
            let a = pet.look
            lastHit = a.props.first { $0.target == id }!.center
            precondition(atlas.target(in: a, at: lastHit) == id)
            pet.touch(head: false, target: id)
            tapFrame = i
          } else if levels ? (i == 126 || i == 1102) : (i == 861) {
            lastHit = CGPoint(x: pet.look.x, y: pet.look.y + 0.46 * pet.h)
            pet.touch(head: false)
            tapFrame = i
          }
          pointer = lastHit
          let chapter = levels ? trick.level.rawValue - 1 : (i < 270 ? 0 : (i < 600 ? 1 : 2))
          let top = [0xfdf0d5, 0xe4f3ff, 0xe3f6e4][chapter]
          let bottom = [0xffcead, 0xcbd8ff, 0xffebba][chapter]
          let wash = CGGradient(
            colorsSpace: space, colors: [c(top), c(bottom)] as CFArray, locations: [0, 1])!
          ctx.drawLinearGradient(wash, start: CGPoint(x: 0, y: 600), end: .zero, options: [])
          let caption: String
          switch trick {
          case .freeze: caption = frame < 126 ? "卡住了？戳一下。" : "吓你一跳！"
          case .folder: caption = frame < 190 ? "谁咬了我的文件夹？" : "……就尝了两口。"
          case .wash: caption = frame < 210 ? "我来帮你擦屏幕！" : "怎么还得我收拾？"
          case .flop: caption = frame < 190 ? "鼠标撞我！赔我一只拖鞋！" : "好啦，不装了。"
          case .poop: caption = frame < 250 ? "我走了。地上那个，麻烦你了。" : "辛苦铲屎官。"
          case .rocket: caption = i < 128 ? "我就轻轻放一个。" : "……刚才谁放的？"
          case .pointers: caption = i < 501 ? "快，把跑出来的四只点掉！" : "一只都没跑掉！"
          case .twins: caption = i < 798 ? "猜猜哪只是真的？" : (i < 861 ? "哎呀，猜错了！" : "被你发现啦。")
          }
          let prefix = levels ? trick.level.title : "0\(chapter + 1)"
          label(prefix + "    /    " + trick.rawValue, at: 553, size: 19, weight: .semibold)
          label(caption, at: 504, size: 34, weight: .bold)
        } else if penguin {
          let k = ease((t - 7.78) / 0.69) - ease((t - 8.85) / 0.6)
          pointer = CGPoint(x: 1020 - 667 * k, y: 365 - 132 * k)
          box = CGRect(
            x: 185 + 78 * (1 - ease((t - 1.3) / 1.25)), y: 88 - 340 * ease((t - 5.85) / 0.52),
            width: 607, height: 215)
          let window = Ledge(id: 1, box: box)
          if i == 0 { pet.perch(Climb(ledge: window, side: -1), at: 428) }
          if i < 351 { pet.updateWindows([window]) }
          if i == 351 {
            precondition(pet.mode == .sit && pet.look.pose == .loaf)
            pet.updateWindows([])
          }
          if i == 658 { pet.request(.snack) }
          if i == 886 { pet.request(.slide) }
          if i == 1069 { pet.request(.chill) }
        } else if mischief {
          // Use the real hover decision and tap handler, without touching the system cursor.
          let enter = ease((t - 0.2) / 0.46)
          let chase = ease((t - 3.12) / 0.68)
          let leave = ease((t - 4.15) / 0.46)
          pointer = CGPoint(
            x: -60 + 183 * enter + 590 * chase + 285 * leave,
            y: 465 - 175 * enter + 108 * sin(.pi * chase) + 142 * leave)
          pet.observePointer(pointer, elapsed: 1 / 60)
        } else {
          let k = ease((t - 20.6) / 0.97) - ease((t - 21.83) / 0.57)
          pointer = CGPoint(x: 1000 - 482 * k, y: 437 - 145 * k)
          box = CGRect(x: 190, y: 87 - 340 * ease((t - 1.0) / 0.46), width: 616, height: 217)
          let window = Ledge(id: 1, box: box)
          if i == 0 { pet.perch(Climb(ledge: window, side: -1), at: 425) }
          if i == 60 { pet.updateWindows([]) }
          if i == 462 { pet.perform(.nose) }
          if i == 684 { pet.perform(.peekaboo) }
          if i == 936 { pet.perform(.sneeze) }
          if i == 1170 { pet.perform(.tumble) }
        }
        if !pranks && i == tapFrame {
          if penguin { precondition(pet.needsComfort) }
          pet.touch(head: !mischief)
          if mischief { precondition(pet.mode == .act(.busted)) }
        }
        pet.tick(1.0 / 60)
        let a = pet.look
        func dot(_ p: CGPoint, _ radius: CGFloat, _ color: CGColor) {
          ctx.setFillColor(color)
          ctx.fillEllipse(
            in: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
        }
        if box.maxY > 0 {
          ctx.saveGState()
          ctx.setShadow(offset: CGSize(width: 0, height: -11), blur: 35, color: c(0x2b4060, 0.17))
          ctx.setFillColor(c(0xffffff, 0.88))
          ctx.addPath(CGPath(roundedRect: box, cornerWidth: 17, cornerHeight: 17, transform: nil))
          ctx.fillPath()
          ctx.restoreGState()
          for (j, color) in [0xf47b73, 0xf5c357, 0x71cf82].enumerated() {
            dot(CGPoint(x: box.minX + 20 + Double(j) * 19, y: box.maxY - 20), 5.6, c(color))
          }
          ctx.setFillColor(c(0x728294, 0.15))
          ctx.fill(CGRect(x: box.minX, y: box.maxY - 39, width: box.width, height: 1))
          let center = CGPoint(x: box.midX, y: box.midY - 19)
          ctx.interpolationQuality = .high
          ctx.draw(
            atlas.badge, in: CGRect(x: center.x - 35, y: center.y - 22, width: 70, height: 45))
        }
        if a.pose != .peek && pet.point.y < area.minY + 55 {
          ctx.saveGState()
          ctx.translateBy(x: a.x, y: area.minY + 5)
          ctx.scaleBy(x: 1, y: 0.15)
          let shadow = CGGradient(
            colorsSpace: space, colors: [c(0x57435b, 0.2), c(0x57435b, 0)] as CFArray,
            locations: [0, 1])!
          ctx.drawRadialGradient(
            shadow, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 105,
            options: []
          )
          ctx.restoreGState()
        }
        atlas.paint(a, in: ctx)
        let showPointer = sneak || mischief || (penguin ? (t > 7.78 && t < 9.48) : (t > 20.6 && t < 22.4))
        if pranks ? (i - tapFrame < 23) : showPointer {
          ctx.saveGState()
          ctx.translateBy(x: pointer.x, y: pointer.y)
          let tap = (t - Double(tapFrame) / 60) / 0.33
          if tap >= 0 && tap < 1 {
            ctx.setStrokeColor(c(0xffffff, 1 - tap))
            ctx.setLineWidth(3.5)
            let radius = 12 + tap * 38
            ctx.strokeEllipse(
              in: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
          }
          let arrow = CGMutablePath()
          arrow.addLines(between: [
            CGPoint(x: 0, y: 0), CGPoint(x: 0, y: -34), CGPoint(x: 8, y: -26),
            CGPoint(x: 14, y: -39), CGPoint(x: 21, y: -36), CGPoint(x: 15, y: -23),
            CGPoint(x: 26, y: -23),
          ])
          arrow.closeSubpath()
          ctx.setLineJoin(.round)
          ctx.setStrokeColor(c(0xffffff))
          ctx.setLineWidth(2)
          ctx.setFillColor(c(0x151515))
          ctx.addPath(arrow)
          ctx.drawPath(using: .fillStroke)
          ctx.restoreGState()
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        if !adapter.append(
          buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 60))
        {
          throw writer.error!
        }
      }
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if let err = writer.error { throw err }
    print("Preview rendered to", url.path)
  }
}
