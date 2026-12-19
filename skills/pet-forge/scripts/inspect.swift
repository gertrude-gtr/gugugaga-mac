import AppKit
import Foundation
import ImageIO

// Run with xcrun swift. One equally spaced grid per sheet, read-only input.
func stop(_ reason: String) -> Never {
    FileHandle.standardError.write(Data(("inspect: " + reason + "\n").utf8))
    exit(2)
}

struct Cell: Encodable {
    let index: Int
    let tile: [Int]  // x, y, width, height in the source image
    let bounds: [Int]?  // visible pixels, not a proposed final crop
    let bottomGap: Int?
    let flags: [String]
}
struct Sheet: Encodable {
    let name: String
    let width, height: Int
    let cells: [Cell]
    var source: String?
}
struct Report: Encodable {
    let columns, rows, alphaCutoff: Int
    var durationsMS: [Int]?
    var sheets = [Sheet]()
}

let usage = """
    xcrun swift scripts/inspect.swift COLS ROWS [options] sheet.png [other.png ...]
      --html NEW.html     Self-contained proof with embedded PNGs
      --timing FILE.json  One integer duration per tile in ms, in reading order
      --desktop           Preview one sheet in a floating Mac window
      --smoke-test        Play one desktop cycle, verify it finished, then exit
      --strict            Exit 1 for any flagged cell, after writing the report
    """

var args = Array(CommandLine.arguments.dropFirst())
if args == ["--help"] {
    print(usage)
    exit(0)
}
guard args.count >= 3, let columns = Int(args[0]), let rows = Int(args[1]),
    (1...128).contains(columns), (1...128).contains(rows), columns * rows <= 4096
else {
    stop(usage)
}
args.removeFirst(2)
var output: URL?
var durations: [Int]?
var desktop = false
var smokeTest = false
var strict = false
func readOption(_ option: String) -> URL {
    guard !args.isEmpty else { stop("Missing path for \(option)") }
    return URL(fileURLWithPath: args.removeFirst())
}
while let option = args.first, option.hasPrefix("--") {
    args.removeFirst()
    if option == "--" { break }
    switch option {
    case "--html":
        output = readOption(option)
        guard output?.pathExtension.lowercased() == "html" else { stop("Use a new .html file") }
    case "--timing":
        let url = readOption(option)
        guard let data = try? Data(contentsOf: url),
            let values = try? JSONDecoder().decode([Int].self, from: data),
            values.count == columns * rows, values.allSatisfy({ (20...10_000).contains($0) })
        else {
            stop("Expected one duration (20–10000 ms) per tile in \(url.lastPathComponent)")
        }
        durations = values
    case "--desktop": desktop = true
    case "--smoke-test":
        desktop = true
        smokeTest = true
    case "--strict": strict = true
    default: stop(usage)
    }
}
guard !args.isEmpty, !desktop || args.count == 1 else { stop(usage) }

func readSheet(_ path: String, cols: Int, rows: Int, cutoff: Int, embed: Bool) throws -> (Sheet, CGImage) {
    let url = URL(fileURLWithPath: path)
    let data = try Data(contentsOf: url, options: .mappedIfSafe)
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
        CGImageSourceGetType(source) as String? == "public.png",
        CGImageSourceGetCount(source) == 1,
        let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
        let w = info[kCGImagePropertyPixelWidth] as? Int,
        let h = info[kCGImagePropertyPixelHeight] as? Int,
        w >= cols, h >= rows, w <= 32_000_000 / h,
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
        CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
        let bitmap = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
        let pixels = bitmap.data?.assumingMemoryBound(to: UInt8.self)
    else {
        stop("\(url.lastPathComponent) requires a static PNG, at least 1 pixel per tile, up to 32 MP")
    }
    bitmap.clear(CGRect(x: 0, y: 0, width: w, height: h))
    bitmap.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    var cells = [Cell]()
    for row in 0..<rows {
        let y0 = row * h / rows
        let y1 = (row + 1) * h / rows
        for col in 0..<cols {
            let x0 = col * w / cols
            let x1 = (col + 1) * w / cols
            var left = x1
            var top = y1
            var right = x0 - 1
            var bottom = y0 - 1
            var opaque = true
            for y in y0..<y1 {
                for x in x0..<x1 {
                    let a = pixels[y * bitmap.bytesPerRow + x * 4 + 3]
                    if a < 255 { opaque = false }
                    if a <= cutoff { continue }
                    left = min(left, x)
                    right = max(right, x)
                    top = min(top, y)
                    bottom = max(bottom, y)
                }
            }
            let empty = bottom < y0
            var flags = [String]()
            if empty { flags.append("empty") }
            if opaque { flags.append("opaque") }
            if !empty && (left == x0 || right == x1 - 1 || top == y0 || bottom == y1 - 1) {
                flags.append("edge")
            }
            cells.append(
                Cell(
                    index: cells.count + 1, tile: [x0, y0, x1 - x0, y1 - y0],
                    bounds: empty ? nil : [left, top, right - left + 1, bottom - top + 1],
                    bottomGap: empty ? nil : y1 - bottom - 1, flags: flags))
        }
    }
    return (
        Sheet(
            name: url.lastPathComponent, width: w, height: h, cells: cells,
            source: embed ? data.base64EncodedString() : nil), image
    )
}

// A one-shot desktop proof, isolated from the pet app and its settings.
// Decode only the current crop. Keep the entire grid cell as the alignment box.
final class Player: NSView {
    let sheet: Sheet
    let source: CGImage
    let times: [Int]
    var index = 0
    var lastDrawn = -1
    var timer: Timer?
    var dragOrigin = NSPoint.zero
    var windowOrigin = NSPoint.zero
    var dragged = false

    init(_ sheet: Sheet, image: CGImage, times: [Int]) {
        self.sheet = sheet
        self.source = image
        self.times = times
        let tile = sheet.cells[0].tile
        let scale = min(192 / CGFloat(tile[3]), 360 / CGFloat(tile[2]))
        super.init(
            frame: NSRect(
                x: 0, y: 0, width: max(1, CGFloat(tile[2]) * scale),
                height: max(1, CGFloat(tile[3]) * scale)))
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let t = sheet.cells[index].tile
        let rect = CGRect(x: t[0], y: t[1], width: t[2], height: t[3])
        guard let image = source.cropping(to: rect), let ctx = NSGraphicsContext.current?.cgContext
        else { stop("Cannot render tile \(index+1)") }
        ctx.clear(bounds)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: bounds)
        lastDrawn = index
    }

    func show(_ next: Int) {
        timer?.invalidate()
        index = next
        needsDisplay = true
        if smokeTest { display() }
        timer = Timer.scheduledTimer(
            withTimeInterval: Double(times[index]) / 1000,
            repeats: false
        ) { [weak self] _ in
            guard let player = self else { return }
            if smokeTest && player.lastDrawn != player.index { stop("Missed a frame") }
            if player.index + 1 < player.times.count {
                player.show(player.index + 1)
            } else if smokeTest {
                guard player.window?.isVisible == true else { stop("Preview window not visible") }
                NSApp.terminate(nil)
            } else {
                player.index = 0
                player.needsDisplay = true
            }
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            NSApp.terminate(nil)
            return
        }
        dragOrigin = NSEvent.mouseLocation
        windowOrigin = window?.frame.origin ?? .zero
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - dragOrigin.x
        let dy = mouse.y - dragOrigin.y
        if !dragged && hypot(dx, dy) < 3 { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: windowOrigin.x + dx, y: windowOrigin.y + dy))
    }
    override func mouseUp(with event: NSEvent) { if !dragged { show(0) } }
    override func rightMouseDown(with event: NSEvent) { NSApp.terminate(nil) }
}

func preview(_ sheet: Sheet, image: CGImage, times: [Int]) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let player = Player(sheet, image: image, times: times)
    let window = NSWindow(contentRect: player.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.level = .floating
    window.contentView = player
    window.center()
    window.orderFrontRegardless()
    player.show(0)
    app.run()
    window.orderOut(nil)
}

do {
    var report = Report(columns: columns, rows: rows, alphaCutoff: 54, durationsMS: durations)
    var previewImage: CGImage?
    for path in args {
        let (sheet, image) = try autoreleasepool {
            try readSheet(path, cols: columns, rows: rows, cutoff: report.alphaCutoff, embed: output != nil)
        }
        report.sheets.append(sheet)
        if desktop { previewImage = image }
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    if let output = output {
        let template = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("assets/proof.html")
        let html = try String(contentsOf: template, encoding: .utf8)
        guard html.contains("/*REPORT*/null") else { stop("Missing report placeholder in proof template") }
        let json = String(decoding: try encoder.encode(report), as: UTF8.self)
            .replacingOccurrences(of: "<", with: "\\u003c")
        let page = html.replacingOccurrences(of: "/*REPORT*/null", with: json)
        try Data(page.utf8).write(to: output, options: .withoutOverwriting)
    }
    for index in report.sheets.indices { report.sheets[index].source = nil }
    FileHandle.standardOutput.write(try encoder.encode(report))
    print("")
    if strict && report.sheets.contains(where: { $0.cells.contains { !$0.flags.isEmpty } }) { exit(1) }
    if let previewImage = previewImage {
        preview(
            report.sheets[0], image: previewImage,
            times: durations ?? Array(repeating: 100, count: columns * rows))
    }
} catch {
    stop(error.localizedDescription)
}
