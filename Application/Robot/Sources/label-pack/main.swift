import Core
import CryptoKit
import Foundation

/// Makes the label catalog the app ships (ARCHITECTURE §4.7): the catalog's seed, as `pack_content.py --seed` writes
/// it, prepared for reading labels, so the app's first scanner opens it instead of building it.
///
///     swift run --package-path Application/Robot label-pack --seed seed.json --out LabelCatalogPack.zlib
let arguments = CommandLine.arguments
func value(_ flag: String) -> String? {
    arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
}
guard let seedPath = value("--seed"), let outPath = value("--out") else {
    FileHandle.standardError.write(Data("usage: label-pack --seed seed.json --out LabelCatalogPack.zlib\n".utf8))
    exit(2)
}
let seed = try Data(contentsOf: URL(fileURLWithPath: seedPath))
let file = try JSONDecoder().decode(CatalogWinesFile.self, from: seed)
let hash = SHA256.hash(data: seed).map { String(format: "%02x", $0) }.joined().prefix(12)
let pack = LabelCatalogPack(revision: "seed-\(hash)", catalog: file.wines)
let data = try pack.encoded()
try data.write(to: URL(fileURLWithPath: outPath))
print("Label catalog: \(file.wines.count) wines, \(data.count / 1024) KB, revision \(pack.revision)")
