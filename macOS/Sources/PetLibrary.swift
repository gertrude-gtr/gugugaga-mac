import Foundation

// Only IDs and titles are indexed. No inactive image data is read at startup.
struct PetLibrary {
  let directory: URL
  let prefs: UserDefaults
  private let key = "importedPetNames"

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
    return package
  }

  func install(_ package: PetPackage, replacing: Bool) throws {
    let id = package.manifest.id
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
  }

  func restored() -> PetPackage? {
    guard let key = prefs.string(forKey: "activePet"), key.hasPrefix("pack.") else { return nil }
    return try? load(String(key.dropFirst(5)))
  }
}
