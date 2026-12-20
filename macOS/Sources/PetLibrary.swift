import Foundation

// Only metadata is indexed. No inactive image data is read at startup.
final class PetLibrary {
  let directory: URL
  let prefs: UserDefaults
  private let key = "importedPetNames"
  private let signedKey = "installedSignedPets"
  private var signedIDs: Set<String> { Set(prefs.stringArray(forKey: signedKey) ?? []) }

  init(directory: URL, prefs: UserDefaults) {
    self.directory = directory
    self.prefs = prefs
  }

  private struct Stamp: Equatable {
    let inode, size: UInt64
    let modified: Date
    let name: String
  }
  private var verifiedLabels: [String: Stamp] = [:]

  // The index alone can never confer a badge. Cache only a successful display
  // check, never the package or trust decision used to load it.
  func originLabel(_ id: String, name: String) -> String {
    guard signedIDs.contains(id) else { return "社区" }
    guard let url = try? file(id),
      let info = try? FileManager.default.attributesOfItem(atPath: url.path),
      info[.type] as? FileAttributeType == .typeRegular,
      let inode = info[.systemFileNumber] as? NSNumber,
      let size = info[.size] as? NSNumber, let date = info[.modificationDate] as? Date
    else { return "待核对" }
    let stamp = Stamp(inode: inode.uint64Value, size: size.uint64Value, modified: date, name: name)
    if verifiedLabels[id] != stamp {
      guard PetPackage.verifiesLabel(at: url, id: id, name: name) else { return "待核对" }
      verifiedLabels[id] = stamp
    }
    return "官方签名"
  }

  func checkReplacement(_ package: PetPackage) throws {
    if !package.isOfficial && signedIDs.contains(package.manifest.id) {
      throw PackError("社区包不能覆盖已安装的官方签名角色。请为二创使用新 ID，可同时保留两只桌宠。")
    }
  }

  var names: [String: String] {
    (prefs.dictionary(forKey: key) as? [String: String] ?? [:]).filter {
      PetManifest.validID($0.key)
    }
  }

  private func file(_ id: String) throws -> URL {
    guard PetManifest.validID(id) else { throw PackError("角色 ID 无效。") }
    return directory.appendingPathComponent(id + ".pet")
  }

  func load(_ id: String) throws -> PetPackage {
    guard names[id] != nil else { throw PackError("此角色已移除。") }
    let package = try PetPackage(contentsOf: file(id))
    guard package.manifest.id == id else { throw PackError("角色包与存档 ID 不匹配，请重新导入。") }
    try checkReplacement(package)
    if package.isOfficial && !signedIDs.contains(id) {
      prefs.set(Array(signedIDs.union([id])), forKey: signedKey)
    }
    return package
  }

  func install(_ package: PetPackage, replacing: Bool) throws {
    let id = package.manifest.id
    try checkReplacement(package)
    let url = try file(id)
    let data = try package.encoded()
    var labels = names
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    if replacing && labels[id] != nil {
      try data.write(to: url, options: .atomic)
    } else {
      guard labels[id] == nil else { throw PackError("已安装相同 ID 的桌宠，请先确认更新。") }
      try data.write(to: url, options: .withoutOverwriting)
    }
    labels[id] = package.manifest.name
    if package.isOfficial { prefs.set(Array(signedIDs.union([id])), forKey: signedKey) }
    verifiedLabels[id] = nil
    prefs.set(labels, forKey: key)
  }

  func remove(_ id: String) throws {
    var labels = names
    guard labels.removeValue(forKey: id) != nil else { throw PackError("此角色未安装。") }
    let url = try file(id)
    if FileManager.default.fileExists(atPath: url.path) {
      // Only remove an installed file, never a directory with unrelated contents.
      guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
        throw PackError("角色包路径异常，未进行删除。")
      }
      try FileManager.default.removeItem(at: url)
    }
    prefs.set(labels, forKey: key)
    prefs.set(Array(signedIDs.subtracting([id])), forKey: signedKey)
    verifiedLabels[id] = nil
  }

  func restored(onFailure: (Error) -> Void = { _ in }) -> PetPackage? {
    guard let key = prefs.string(forKey: "activePet"), key.hasPrefix("pack.") else { return nil }
    do { return try load(String(key.dropFirst(5))) }
    catch { onFailure(error); return nil }
  }
}
