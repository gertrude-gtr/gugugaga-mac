// Finder needs the actual volume properties of the HFS+ disk image.
import Foundation

let background = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = URL(fileURLWithPath: CommandLine.arguments[2])
let data = try background.bookmarkData(options: .suitableForBookmarkFile,
                                       includingResourceValuesForKeys: nil, relativeTo: nil)
try data.write(to: destination)
