import AVFoundation
import AppKit

// A synthetic desktop, driven by the same motion and pose logic as the app.
// It never records display contents.
@main struct Preview {
  static func main() throws {
    let width = 960
    let height = 600
    let atlas = Atlas(URL(fileURLWithPath: "../造型素材", isDirectory: true))
    let area = CGRect(x: 0, y: 68, width: width, height: height - 68)
    let pet = Pet(bounds: area, size: 293)
    pet.point.x = 425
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
    func c(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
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
    for i in 0..<1464 {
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
        let box = CGRect(x: 190, y: 87 - 340 * ease((t - 1.0) / 0.46), width: 616, height: 217)
        let window = Ledge(id: 1, box: box)
        if i == 0 { pet.perch(Climb(ledge: window, side: -1), at: 425) }
        if i == 60 { pet.updateWindows([]) }
        if i == 462 { pet.perform(.nose) }
        if i == 684 { pet.perform(.peekaboo) }
        if i == 936 { pet.perform(.sneeze) }
        if i == 1170 { pet.perform(.tumble) }
        if i == 1300 { pet.touch(head: true) }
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
            atlas.snout, in: CGRect(x: center.x - 35, y: center.y - 22, width: 70, height: 45))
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
        if t > 20.6 && t < 22.4 {
          let k = ease((t - 20.6) / 0.97) - ease((t - 21.83) / 0.57)
          ctx.saveGState()
          ctx.translateBy(x: 1000 - 482 * k, y: 437 - 145 * k)
          let tap = (t - Double(1300) / 60) / 0.33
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
