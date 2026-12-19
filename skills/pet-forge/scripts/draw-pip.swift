// Pip's little sneeze. Local drawing coordinates are in points, y down.
import CoreGraphics
import Foundation
import ImageIO

let size = 240
typealias C = CGFloat
let cocoa = 0x273a3e
let jade = 0x326363
let jadeLight = 0x48817b
let jadeDark = 0x24494e
let leaf = 0x9bd958
let leafShade = 0x49a064
let stem = 0x244b3f
let orange = 0xffae40
let apricot = 0xf77942
let peach = 0xff9b80
let cream = 0xfff4d8

func col(_ hex: Int, _ alpha: C = 1) -> CGColor {
    CGColor(red: C(hex >> 16) / 255, green: C(hex >> 8 & 255) / 255, blue: C(hex & 255) / 255, alpha: alpha)
}

struct Draw {
    let c: CGContext

    func line(_ path: CGPath, _ ink: Int, _ weight: C) {
        c.setLineCap(.round)
        c.setLineJoin(.round)
        c.setStrokeColor(col(ink))
        c.setLineWidth(weight)
        c.addPath(path)
        c.strokePath()
    }

    func shape(_ p: CGPath, _ color: Int, _ edge: Int? = nil, _ weight: C = 3.6) {
        c.setFillColor(col(color))
        c.addPath(p)
        c.fillPath()
        if let edge = edge { line(p, edge, weight) }
    }

    func oval(_ x: C, _ y: C, _ w: C, _ h: C, _ color: Int, _ edge: Int? = nil, _ weight: C = 3.6) {
        shape(
            CGPath(ellipseIn: CGRect(x: x - w, y: y - h, width: 2 * w, height: 2 * h), transform: nil), color,
            edge, weight)
    }

    func at(_ x: C, _ y: C, _ angle: C = 0, _ sx: C = 1, _ sy: C = 1, _ work: () -> Void) {
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: angle)
        c.scaleBy(x: sx, y: sy)
        work()
        c.restoreGState()
    }

    // One or more connected cubic curves.
    func p(_ x: C, _ y: C, _ points: C...) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x, y: y))
        for i in stride(from: 0, to: points.count, by: 6) {
            path.addCurve(
                to: CGPoint(x: points[i + 4], y: points[i + 5]),
                control1: CGPoint(x: points[i], y: points[i + 1]),
                control2: CGPoint(x: points[i + 2], y: points[i + 3]))
        }
        return path
    }

    func sprout(_ bloom: C, _ tilt: C) {
        at(0, 2, tilt) {
            line(p(0, 2, 0, -7, 0, -15, -3, -24), stem, 5)
            at(-1, -11, 0.15 + bloom * 0.12) {
                shape(p(1, 1, -7, -18, -25, -22, -38, -13, -30, 1, -20, 6, 1, 1), leafShade, stem)
                line(p(-5, -1, -14, -6, -20, -8, -26, -8), 0x9ad761, 2.4)
            }
            at(-1, -10, -0.14 + bloom * 0.35) {
                shape(p(0, 0, 5, -24, 22, -28, 35, -22, 34, -6, 21, 4, 0, 0), leaf, stem)
                line(p(4, -2, 9, -9, 15, -13, 21, -15), leafShade, 2.4)
                oval(25, -18, 3.2, 1.9, 0xe9f68a)
            }
            if bloom > 0 {
                at(-4, -24 - bloom * 12, 0.13, bloom, bloom) {
                    for k in 0..<5 {
                        at(0, 0, C(k) * (.pi * 2 / 5)) {
                            oval(0, -9.5, 9.5, 11.5, 0xff6d55, 0x783b34, 3.2)
                        }
                    }
                    for k in 0..<5 {
                        at(0, 0, C(k) * (.pi * 2 / 5)) {
                            oval(0, -9.5, 9.3, 11.3, 0xff8166)
                            oval(0, -15, 3, 2.5, 0xffbc9c)
                        }
                    }
                    oval(0, 0, 8, 8, 0xffce50, 0x8e452e, 2.7)
                    oval(-2, -3, 3, 2, cream)
                }
            }
        }
    }

    func face(_ i: Int) {
        let light = p(
            -48, 24, -63, -20, -30, -46, -2, -29, 19, -47, 50, -32, 49, -4,
            56, 40, 31, 57, -1, 56, -24, 56, -44, 43, -48, 24)
        shape(light, cream)
        shape(p(-42, 33, -23, 55, 23, 58, 45, 23, 36, 61, -27, 71, -42, 33), 0xf6dca9)
        for s: C in [-1, 1] {
            at(s * 26, 0, 0, s, 1) {
                oval(7, 11, 10.2, 6.3, peach)
                for d: C in [4, 10] { line(p(d - 1.5, 12, d, 11, d, 10, d + 1.5, 9), 0xe87061, 1.6) }
                switch i {
                case 1, 7:
                    line(p(-6, 3, -3, 4, 3, 4, 6, 2), cocoa, 4.6)
                case 3, 4, 5, 6:
                    line(p(7, -6, 1, -2, -2, 1, -6, 3, 0, 4, 3, 4, 8, 6), cocoa, 4.5)
                case 10, 11:
                    line(p(-7, 3, -4, -7, 4, -7, 7, 2), cocoa, 4.6)
                default:
                    let up: C = [2, 8, 9].contains(i) ? -6 : 0
                    let x: C = i == 9 ? -7 : -1
                    oval(x, up, i == 9 ? 9 : 8, 10, cocoa)
                    oval(x - s * 2.2, up - 3.7, 3, 3, 0xffffff)
                    if i == 9 { line(p(-6, -20, -5, -22, 0, -23, 2, -22), cocoa, 2.4) }
                }
            }
        }
        let mouth: C = i == 4 || i == 5 ? 25 : i == 2 ? 13 : i == 10 ? 9 : 4.5
        at(0, i == 2 ? 0 : 6) {
            shape(
                p(-11, 0, -8, mouth * 1.35, 6, mouth * 1.35, 11, 0, 8, -4, -8, -4, -11, 0),
                mouth > 5 ? 0x843633 : apricot, 0x663425, 3.1)
            if mouth > 6 { oval(-0.5, mouth * 0.72, 5, mouth * 0.24, 0xff887a) }
            shape(p(-12, 0, -7, -11, 7, -11, 12, 0, 9, 5, -9, 5, -12, 0), orange, 0x663425, 3.1)
            oval(-2, -4, 3, 1.3, 0xffde84)
        }
    }

    func spark(_ x: C, _ y: C, _ r: C) {
        at(x, y, 0, r, r) {
            shape(
                p(
                    0, -1, 0, -0.38, 0.2, -0.12, 0.75, 0, 0.2, 0.12, 0, 0.38, 0, 1, 0, 0.38, -0.2, 0.12, -0.75,
                    0, -0.2, -0.12, 0, -0.38, 0, -1), 0xffc847, 0xcb7728, 1.4 / r)
        }
    }

    // Pose order follows the rows in examples/pip/README.md. Feet are anchored
    // independently so that the body can lean and squash without sliding.
    func bird(_ i: Int) {
        let w: C = [1, 1.01, 0.94, 1.11, 0.99, 0.97, 1.14, 0.97, 1, 1, 1.02, 1][i]
        let h: C = [1, 0.97, 1.07, 0.84, 1.02, 1, 0.82, 1.035, 1, 1, 0.98, 1][i]
        let lift: C = [0, 0, 0, 0, 11, 16, 0, 0, 0, 0, 0, 0][i]
        let lean: C = [0, -0.03, -0.14, 0.08, 0.19, 0.09, 0.02, -0.04, 0, -0.075, 0.06, 0][i]
        let bloom: C = [0, 0, 0, 0, 0.45, 0.86, 1.12, 0.98, 1, 1, 1.04, 0.45][i]
        let flap: C = [0.34, 0.30, 1.0, -0.32, 1.45, 1.72, 0.22, 0.72, 0.42, 0.30, -0.73, 0.22][i]
        let tilt: C = [-0.14, -0.1, -0.39, 0.39, -0.22, -0.12, 0.45, -0.15, 0.08, 0.29, -0.13, -0.24][i]
        for s: C in [-1, 1] {
            at(120 + s * 25, 212 - lift + (lift > 0 ? s * 25 * lean + 2 : 0), 0, s, 1) {
                at(0, 0, lift > 0 ? -0.48 : 0) {
                    shape(
                        p(-9, 4, -15, -8, 0, -15, 11, -8, 20, -2, 16, 5, 12, 6, 6, 7, -6, 7, -9, 4), orange,
                        cocoa)
                    line(p(7, 5, 8, 4, 8, 1, 7, 0), 0xda6731, 2)
                }
            }
        }
        at(120, 209 - lift, lean, w, h) {
            let body = p(
                0, 0, -40, 0, -68, -13, -64, -56, -61, -103, -46, -133, 0, -133,
                46, -133, 61, -103, 64, -56, 68, -13, 40, 0, 0, 0)
            shape(body, jadeDark, cocoa, 4.4)
            shape(
                p(-61, -52, -61, -99, -43, -131, 0, -131, 45, -131, 58, -96, 61, -55, 54, 8, -46, 14, -61, -52),
                jade)
            shape(p(-52, -84, -44, -129, -7, -137, 18, -125, -13, -127, -36, -114, -52, -84), jadeLight)
            for s: C in [-1, 1] {
                at(s * 32, -107, 0, s, 1) {
                    oval(0, 0, 3.6, 2.5, 0x78aaa0)
                    oval(8, 6, 2.4, 2.3, 0x78aaa0)
                }
            }
            at(0, -133) { sprout(bloom, tilt) }
            at(0, [2, 9].contains(i) ? -73 : -63) { face(i) }
            for s: C in [-1, 1] {
                at(54 * s, -55, 0, s, 1) {
                    at(0, 0, -flap) {
                        shape(
                            p(-7, 1, -9, 20, -4, 37, 9, 41, 20, 43, 19, 28, 15, 14, 10, -2, -1, -9, -7, 1),
                            jadeDark, cocoa, 3.7)
                        line(p(1, 6, 0, 12, 2, 19, 4, 23), jadeLight, 3.8)
                    }
                }
            }
        }
        if i == 4 || i == 5 {
            spark(39, 68, 9)
            spark(200, 46, 7)
            for s: C in [-1, 1] {
                line(p(120 + s * 90, 179, 120 + s * 87, 183, 120 + s * 84, 186, 120 + s * 82, 187), 0x6ea799, 4)
            }
        }
        if [6, 7, 8, 10].contains(i) {
            spark(60, 64, i == 7 ? 13 : 8)
            spark(186, 79, i == 6 ? 7 : 12)
            if i == 10 { spark(201, 62, 5) }
        }
    }
}

// Render the sample into an empty directory, never over a contributor's files.
guard CommandLine.arguments.count == 2 else {
    fputs("Usage: xcrun swift scripts/draw-pip.swift EMPTY_DIRECTORY\n", stderr)
    exit(2)
}
let here = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
guard let contents = try? FileManager.default.contentsOfDirectory(atPath: here.path),
    contents.isEmpty
else {
    fputs("Provide an existing empty output directory.\n", stderr)
    exit(2)
}
let json = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("examples/pip/timing.json")
guard let data = try? Data(contentsOf: json),
    let times = try? JSONDecoder().decode([Int].self, from: data),
    times.count == 12, times.allSatisfy({ (20...10_000).contains($0) })
else {
    fputs("Expected 12 valid frame durations in examples/pip/timing.json.\n", stderr)
    exit(2)
}

func scene(_ columns: Int, _ rows: Int, _ scale: Int, frame: Int? = nil, matte: Bool = false) -> CGImage {
    let w = size * columns * scale
    let h = size * rows * scale
    let c = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: C(h))
    c.scaleBy(x: C(scale), y: -C(scale))
    let d = Draw(c: c)
    for j in 0..<columns * rows {
        d.at(C(j % columns * size), C(j / columns * size)) {
            if matte {
                c.setFillColor(col(0xf6f4e9))
                c.fill(CGRect(x: 0, y: 0, width: size, height: size))
                d.oval(120, 218, [4, 5].contains(frame!) ? 30 : 55, 6, 0xd9dfcb)
            }
            d.bird(frame ?? j)
        }
    }
    return c.makeImage()!
}

func png(_ image: CGImage, _ name: String) {
    let dest = CGImageDestinationCreateWithURL(
        here.appendingPathComponent(name) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    precondition(CGImageDestinationFinalize(dest))
}
png(scene(1, 1, 2, frame: 0), "reference.png")
png(scene(4, 3, 1), "sneeze.png")
let gif = CGImageDestinationCreateWithURL(
    here.appendingPathComponent("pip.gif") as CFURL, "com.compuserve.gif" as CFString, times.count, nil)!
CGImageDestinationSetProperties(
    gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (i, time) in times.enumerated() {
    CGImageDestinationAddImage(
        gif, scene(1, 1, 1, frame: i, matte: true),
        [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: Double(time) / 1000]] as CFDictionary)
}
precondition(CGImageDestinationFinalize(gif))
