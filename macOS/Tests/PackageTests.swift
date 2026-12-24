import Foundation

enum PackageTests {
  private static func reject(_ block: () throws -> Void) {
    do {
      try block()
      assertionFailure("Invalid package accepted")
    } catch {}
  }

  static func check() throws {
    let sample = URL(fileURLWithPath: "../skills/pet-forge/examples/pip")
    let original = try Data(contentsOf: sample.appendingPathComponent("manifest.json"))
    let png = try Data(contentsOf: sample.appendingPathComponent("sneeze.png"))
    let decoder = JSONDecoder()
    let m = try decoder.decode(PetManifest.self, from: original)
    let pack = try PetPackage(manifest: m, png: png)
    let timing = try decoder.decode(
      [Int].self, from: Data(contentsOf: sample.appendingPathComponent("timing.json")))
    assert(m.clips["tap"]?.ms == timing)
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let suite = "macpet.pack." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    let library = PetLibrary(directory: folder, prefs: prefs)
    defer {
      prefs.removePersistentDomain(forName: suite)
      try? FileManager.default.removeItem(at: folder)
    }

    func modified(_ change: (inout [String: Any]) -> Void) throws -> PetPackage {
      var object = try JSONSerialization.jsonObject(with: original) as! [String: Any]
      change(&object)
      let bytes = try JSONSerialization.data(withJSONObject: object)
      return try PetPackage(manifest: decoder.decode(PetManifest.self, from: bytes), png: png)
    }

    let aliases = ["sneak": "doubleTap", "caught": "pat", "welcome": "tease"]
    let adaptive = try modified { $0["behavior"] = aliases }
    let adaptiveKind = PetKind.imported(adaptive.manifest)
    CompanionTests.interaction(adaptiveKind, rate: 30, success: .routine("doubleTap"), caught: .routine("pat"))
    CompanionTests.returning(adaptiveKind, greeting: .routine("tease"))
    CompanionTests.interaction(.imported(m), rate: 30, success: .routine("tap"), caught: .routine("tease"))
    CompanionTests.returning(.imported(m), greeting: .routine("tap"))
    for invalid in [["exec": "tap"], ["caught": "../tap"], ["sneak": "walk"], ["welcome": "greet"]] {
      reject { _ = try modified { $0["behavior"] = invalid } }
    }
    for delays in [[9000], [Int.max, 100]] {
      reject {
        _ = try modified {
          $0["behavior"] = ["sneak": "tap"]
          $0["clips"] = ["idle": ["frames": [1], "ms": [200]],
            "tap": ["frames": Array(repeating: 1, count: delays.count), "ms": delays]]
        }
      }
    }

    // Release verification requires only the public key and the distributed file.
    let release = sample.appendingPathComponent("Pip.pet")
    let signed = try PetPackage(contentsOf: release)
    let bytes = try Data(contentsOf: release)
    let exported = try signed.encoded()
    assert(exported == bytes && signed.isOfficial && !pack.isOfficial)
    let scratch = folder.appendingPathComponent("edited.pet")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let adaptiveURL = folder.appendingPathComponent("adaptive.pet")
    try adaptive.encoded().write(to: adaptiveURL)
    let adaptiveCopy = try PetPackage(contentsOf: adaptiveURL)
    assert(adaptiveCopy.manifest.behavior == aliases && !adaptiveCopy.isOfficial)
    print("PASS · optional PetForge behavior, fallback clips, validation and round trip")
    let communityBytes = try pack.encoded()
    func edit(_ change: (inout [String: Any]) -> Void) throws -> Data {
      var object = try JSONSerialization.jsonObject(with: bytes) as! [String: Any]
      change(&object)
      return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }
    let unsigned = try edit { $0["signature"] = nil }
    try unsigned.write(to: scratch)
    let decodedUnsigned = try PetPackage(contentsOf: scratch)
    let rebuilt = try decodedUnsigned.encoded()
    assert(!decodedUnsigned.isOfficial && rebuilt == communityBytes)
    let changedAuthor = Data(String(decoding: bytes, as: UTF8.self)
      .replacingOccurrences(of: "gugugaga-mac", with: "another-user").utf8)
    assert(changedAuthor != bytes)
    for invalid in [
      changedAuthor,
      bytes + Data([0x20]),
      try edit { $0["signature"] = NSNull() },
      try edit { $0["signature"] = Data(repeating: 0, count: 64).base64EncodedString() },
      try edit { $0["voice"] = Data([1, 2, 3]).base64EncodedString() },
      try edit { $0["png"] = Data([1, 2, 3]).base64EncodedString() },
      try edit { $0["official"] = true },
      try edit {
        var manifest = $0["manifest"] as! [String: Any]
        manifest["author"] = "Other"
        $0["manifest"] = manifest
      },
    ] {
      // URL resource values may cache the size of a previous fixture.
      let invalidURL = folder.appendingPathComponent(UUID().uuidString + ".pet")
      try invalid.write(to: invalidURL)
      reject { _ = try PetPackage(contentsOf: invalidURL) }
    }
    try library.install(pack, replacing: false)
    assert(library.originLabel(m.id, name: m.name) == "社区")
    try library.install(signed, replacing: true)
    let reopened = PetLibrary(directory: folder, prefs: prefs)
    let verified = try reopened.load(m.id)
    assert(verified.isOfficial && reopened.originLabel(m.id, name: m.name) == "官方签名")
    assert(reopened.originLabel(m.id, name: "另一个名字") == "待核对")
    reject { try reopened.install(pack, replacing: true) }
    let installed = folder.appendingPathComponent(m.id + ".pet")
    let roundTrip = try Data(contentsOf: installed)
    assert(roundTrip == bytes)
    try unsigned.write(to: installed, options: .atomic)
    assert(reopened.originLabel(m.id, name: m.name) == "待核对")
    reject { _ = try reopened.load(m.id) }
    prefs.set("pack." + m.id, forKey: "activePet")
    var warned = false
    let unavailable = reopened.restored { _ in warned = true }
    assert(warned && unavailable == nil)
    try reopened.remove(m.id)
    prefs.removeObject(forKey: "activePet")
    print("PASS · official signature, clean export, community upgrade, tamper rejection and safe fallback")

    for invalid in [
      "", "../escape", "a..b", "AB", "cat.pet/", "a\nb", ".", "left\\right",
      "x" + String(repeating: "y", count: 64),
    ] {
      reject { _ = try modified { $0["id"] = invalid } }
    }
    reject { _ = try modified { $0["version"] = 2 } }
    reject { _ = try modified { $0["columns"] = Int.max } }
    reject { _ = try modified { $0["groundInset"] = 90 } }
    reject { _ = try modified { $0["author"] = "" } }
    reject { _ = try PetPackage(manifest: m, png: Data()) }
    reject {
      _ = try PetPackage(manifest: m, png: Data(contentsOf: sample.appendingPathComponent("pip.gif")))
    }
    for bad in [
      ["frames": [0], "ms": [100]], ["frames": [13], "ms": [200]],
      ["frames": [1, 2], "ms": [100]], ["frames": [1], "ms": [0]],
      ["frames": [1], "ms": [Int.max]], ["frames": [], "ms": []],
    ] {
      reject {
        _ = try modified {
          var clips = $0["clips"] as! [String: Any]
          clips["tap"] = bad
          $0["clips"] = clips
        }
      }
    }
    reject { _ = try modified { $0["clips"] = [:] } }
    reject { _ = try library.load("../outside") }
    print("PASS · .pet data validation, identifiers, versions, dimensions, clips and file format")

    try library.install(pack, replacing: false)
    reject { try library.install(pack, replacing: false) }
    let cat = try modified {
      $0["name"] = "另一只"
      $0["id"] = "studio.cat"
      $0["mirror"] = true
      var clips = $0["clips"] as! [String: Any]
      clips = clips.filter { ["idle", "tap"].contains($0.key) }
      $0["clips"] = clips
    }
    try library.install(cat, replacing: false)
    let loaded = try library.load(m.id)
    assert(loaded.png == png && library.names.count == 2)
    let voice = try VoiceClip(URL(fileURLWithPath: "Voice/upset.wav")).extract(from: 0, to: 0.2)
    let voiced = try PetPackage(manifest: m, png: png, voice: voice)
    let voicedURL = folder.appendingPathComponent("voice-test.pet")
    try voiced.encoded().write(to: voicedURL)
    let reloaded = try PetPackage(contentsOf: voicedURL)
    assert(reloaded.voice == voice && loaded.voice == nil)
    reject { _ = try PetPackage(manifest: m, png: png, voice: png) }
    reject {
      _ = try modified {
        $0["traits"] = ["affection": 1.1, "curiosity": 0.2, "caution": 0.2, "drowsiness": 0.2]
      }
    }
    let area = CGRect(x: -400, y: 40, width: 1400, height: 800)
    let store = PetStore(prefs: prefs)
    let kind = PetKind.imported(loaded.manifest)
    let pet = store.load(kind, bounds: area, size: 144)
    let other = PetKind.imported(cat.manifest)
    let legacy = URL(fileURLWithPath: "/tmp/recording.wav")
    assert(kind.recording(beside: legacy) != other.recording(beside: legacy))
    assert(other.recording(beside: legacy) != PetKind.baby.recording(beside: legacy))
    assert(pet.memory.habits.curiosity == 0.9 && pet.memory.habits.caution == 0.25)
    let art = Atlas(package: loaded, pixelHeight: 144)
    for scale in [108, 144, 192, 288, 384] {
      art.resize(to: scale)
      pet.reset(area)
      pet.touch(head: false)
      var seen = Set<Int>()
      for _ in 0..<170 {
        let look = pet.look
        seen.insert(look.tile!)
        let sprite = art.sprite(look)
        assert(!sprite.contains(x: 0, y: 0, mirrored: false))
        assert(sprite.alpha.contains { $0 != 0 })
        assert(look.shoe == nil && art.cachedBytes <= Atlas.capacity)
        pet.tick(1 / 60)
      }
      assert(seen.count == 12 && pet.mode == .idle)
      art.clear()
      assert(art.cachedBytes == 0)
    }
    pet.touch(head: true)
    assert(pet.mode == .routine("pat") && pet.memory.bond > 0)
    pet.touch(head: false)
    assert(pet.mode == .routine("doubleTap"))
    pet.touch(head: false)
    assert(pet.mode == .routine("tease"))
    pet.carry(to: CGPoint(x: 0, y: 460), on: area)
    assert(pet.look.tile == 3)
    pet.drop()
    for _ in 0..<180 where pet.mode == .fall { pet.tick(1 / 60) }
    assert(pet.mode == .land && pet.look.tile == 4 && !pet.needsComfort)
    for _ in 0..<60 { pet.tick(1 / 60) }
    assert(pet.mode == .idle && pet.point.y == area.minY)
    pet.playful = false
    pet.level = .wild
    store.save(pet)
    let restored = library.restored()!
    assert(restored.manifest.id == m.id)
    assert(!store.load(kind, bounds: area, size: 144).playful)
    assert(store.load(.baby, bounds: area, size: 144).memory.bond == 0)
    let second = store.load(other, bounds: area, size: 144)
    assert(second.memory.bond == 0 && second.playful && second.level == .playful)
    second.touch(head: true)
    assert(second.mode == .routine("tap"))
    second.walk(to: -100)
    second.tick(0.1)
    assert(second.look.flip && second.look.tile == 1)
    for _ in 0..<8000 {
      second.tick(1 / 30)
      assert(second.look.tile != nil && second.look.shoe == nil && !second.realPointerAct)
    }
    let updated = try modified { $0["name"] = "噗芽 2" }
    try library.install(updated, replacing: true)
    assert(
      library.restored()?.manifest.name == "噗芽 2"
        && store.load(kind, bounds: area, size: 144).level == .wild
        && store.load(kind, bounds: area, size: 144).memory.bond > 0)
    let file = folder.appendingPathComponent(m.id + ".pet")
    try cat.encoded().write(to: file)
    assert(library.restored() == nil && store.selected == .baby)
    try Data("bad".utf8).write(to: file)
    assert(library.restored() == nil)
    try library.remove(m.id)
    assert(library.names.count == 1 && !FileManager.default.fileExists(atPath: file.path))
    assert(library.restored() == nil)
    try library.install(loaded, replacing: false)
    assert(library.restored()?.manifest.name == "噗芽")
    print(
      "PASS · two independent imported pets, update, restart, fallback, memory, 12 frames, tap, fall, cache"
    )
  }
}
