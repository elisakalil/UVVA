import CatalogRobot
import Core
import Foundation

/// `catalog-robot [--dry-run]`, configured by the environment:
///
/// - `CLOUDKIT_KEY_ID`, `CLOUDKIT_PRIVATE_KEY`: the server-to-server key of the CloudKit Dashboard (PEM).
/// - `CLOUDKIT_ENVIRONMENT`: `development` or `production`.
/// - `CLOUDKIT_CONTAINER`: `iCloud.app.uvva` unless given.
/// - `CATALOG_SEED`: the file `pack_content.py --seed` wrote.
/// - `GRAPE_CATALOG`: optional JSON file containing the app’s grape catalog.
/// - `CATALOG_TEXTS_PT_BR`: optional JSON mapping source text to translated text.
/// - `CATALOG_TRANSLATION_API_KEY`: optional OpenAI API key to translate new public texts.
let environment = ProcessInfo.processInfo.environment

func required(_ name: String) -> String {
    guard let value = environment[name], !value.isEmpty else {
        FileHandle.standardError.write(Data("Missing \(name)\n".utf8))
        exit(2)
    }
    return value
}

do {
    let cloud = try CloudKitWeb(container: environment["CLOUDKIT_CONTAINER"] ?? "iCloud.app.uvva",
                                environment: required("CLOUDKIT_ENVIRONMENT"),
                                keyID: required("CLOUDKIT_KEY_ID"),
                                privateKeyPEM: required("CLOUDKIT_PRIVATE_KEY"))
    let seed = try JSONDecoder().decode(CatalogWinesFile.self,
                                        from: Data(contentsOf: URL(fileURLWithPath: required("CATALOG_SEED")))).wines
    let portugueseTexts = try environment["CATALOG_TEXTS_PT_BR"].map {
        try JSONDecoder().decode([String: String].self, from: Data(contentsOf: URL(fileURLWithPath: $0)))
    } ?? [:]
    let translator = environment["CATALOG_TRANSLATION_API_KEY"]
        .flatMap { $0.isEmpty ? nil : OpenAICatalogTranslator(key: $0) }
    let robot = CatalogRobot(cloud: cloud, seed: seed, dryRun: CommandLine.arguments.contains("--dry-run"),
                             portugueseTexts: portugueseTexts, translator: translator?.translate)
    let grapes = try environment["GRAPE_CATALOG"].map { try Data(contentsOf: URL(fileURLWithPath: $0)) }
    try await robot.run()
    if let grapes { try await robot.publishGrapeCatalog(grapes) }
} catch {
    let message = "Robot failed: \(error.localizedDescription)"
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    if environment["GITHUB_ACTIONS"] == "true" {
        // An annotation: shown on the run's page, and read by the API, without signing in to read the logs.
        print("::error title=Catalog robot (\(environment["CLOUDKIT_ENVIRONMENT"] ?? "?"))::"
            + message.replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "\n", with: "%0A"))
    }
    exit(1)
}
