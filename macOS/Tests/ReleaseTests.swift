import Foundation

extension SignRelease {
  // This function receives only an ephemeral public key and disposable copies.
  static func testCopies(app: URL, zip: URL, key: AppRelease.PublicKey) throws {
    guard AppRelease.inspect(app) == .invalid, !AppRelease.verifyArchive(zip) else {
      fail("不应信任测试密钥。")
    }
    let fm = FileManager.default
    let parent = app.deletingLastPathComponent()
    _ = try run("/usr/bin/ditto", ["-x", "-k", zip.path, parent.appendingPathComponent("unzipped").path])
    let restored = parent.appendingPathComponent("unzipped/" + app.lastPathComponent)
    guard AppRelease.inspect(restored, using: key) == .verified else { fail("解压副本") }
    // The release integration test mounts a real disk image. Here check the
    // detached signature and format boundary without mounting any test data.
    let sample = parent.appendingPathComponent("sample.dmg")
    let testKey = Key()
    var data = Data(repeating: 0, count: 1024)
    data.replaceSubrange(512..<516, with: "koly".utf8)
    try data.write(to: sample)
    try signArchive(sample, with: testKey)
    guard !AppRelease.verifyArchive(sample, using: key) else { fail("错误的 DMG 公钥。") }
    data[0] = 1
    try data.write(to: sample)
    guard !AppRelease.verifyArchive(sample, using: testKey.publicKey) else { fail("未检测到 DMG 更改。") }

    func change(_ file: String, to bytes: Data?, expected: AppRelease.Status = .invalid) throws {
      let copy = parent.appendingPathComponent("edited.app")
      try fm.copyItem(at: app, to: copy)
      let dest = copy.appendingPathComponent(file)
      if let bytes {
        try bytes.write(to: dest, options: .atomic)
      } else {
        try fm.removeItem(at: dest)
      }
      _ = try run("/usr/bin/codesign", ["--force", "--sign", "-", copy.path])
      _ = try run("/usr/bin/codesign", ["--verify", "--strict", copy.path])
      guard AppRelease.inspect(copy, using: key) == expected else { fail("误判 \(file)") }
      try fm.removeItem(at: copy)
    }

    let resource = "Contents/Resources/Voice/hello.wav"
    try change(resource, to: Data("modified".utf8))
    try change(resource, to: nil)
    try change("Contents/Resources/Gugu.icns", to: Data("modified".utf8))
    try change("Contents/Resources/New.txt", to: Data())
    let info = "Contents/Info.plist"
    let plist = try String(contentsOf: app.appendingPathComponent(info), encoding: .utf8)
    try change(info, to: Data((plist + "\n").utf8))
    try change(AppRelease.receipt, to: Data(repeating: 0xff, count: 68))
    try change(AppRelease.receipt, to: Data())
    try change(AppRelease.receipt, to: nil, expected: .unsigned)

    // Modify the harmless project marker inside a copy of the executable, then re-sign.
    let binary = "Contents/MacOS/Gugu"
    var code = try Data(contentsOf: app.appendingPathComponent(binary))
    guard let range = code.range(of: Data("GUGU-ORIGIN/1|".utf8)) else { fail("测试缺少来源标记。") }
    code[range.lowerBound] = 88
    try code.write(to: app.appendingPathComponent(binary))
    _ = try run("/usr/bin/codesign", ["--force", "--sign", "-", app.path])
    _ = try run("/usr/bin/codesign", ["--verify", "--strict", app.path])
    guard AppRelease.inspect(app, using: key) == .invalid else { fail("未检测到程序更改。") }

    let handle = try FileHandle(forWritingTo: zip)
    try handle.seek(toOffset: 256)
    let original = try Data(contentsOf: zip, options: .mappedIfSafe)[256]
    try handle.write(contentsOf: Data([original ^ 1]))
    try handle.close()
    guard !AppRelease.verifyArchive(zip, using: key) else { fail("未检测到 ZIP 更改。") }
    try fm.removeItem(at: zip.appendingPathExtension("sig"))
    guard !AppRelease.verifyArchive(zip, using: key) else { fail("缺少 ZIP 签名。") }
    print("PASS · test key, ZIP round trip, changed ZIP, wrong key, receipt, files, plist and re-signed executable")
  }
}
