import Core
import Foundation
import FoundationModels
import OSLog

/// Says why each wine of a table was picked with the model on the phone, when there is one (iOS 26 with Apple
/// Intelligence), in one sentence for someone new to wine (FRI-R15a "Selected wines"). The app gives it what to
/// say, in the phone's language: how the wine is for the guests' palates, what in it meets the dish and the dish's
/// ingredients. A sentence that leaves any of it out, or says more, is dropped for the app's own.
struct DevicePairingExplainer: PairingExplaining {
    func explain(_ pairings: [PairingBrief]) async -> [String?] {
        if #available(iOS 26.0, *) {
            return await FoundationPairingExplainer().explain(pairings)
        }
        return pairings.map { _ in nil }
    }
}

@available(iOS 26.0, *)
private struct FoundationPairingExplainer {
    private let model = SystemLanguageModel.default
    private let logger = Logger(subsystem: "app.uvva", category: "friends")
    private let language = Language.current

    /// Each course in a session of its own, so one sentence doesn't copy the shape of the one before.
    func explain(_ pairings: [PairingBrief]) async -> [String?] {
        guard case .available = model.availability else { return pairings.map { _ in nil } }
        var sentences: [String?] = []
        for brief in pairings {
            guard !Task.isCancelled else { sentences.append(nil); continue }
            do {
                let session = LanguageModelSession(model: model, instructions: language.instructions)
                let answer = try await session.respond(to: language.prompt(for: brief))
                let sentence = Self.checked(answer.content, for: brief, language: language)
                if sentence == nil { logger.info("Pairing sentence dropped: \(answer.content, privacy: .public)") }
                sentences.append(sentence)
            } catch let error as LanguageModelSession.GenerationError {
                logger.error("Pairing not written: \(FoundationModelSupport.describe(error), privacy: .public)")
                sentences.append(nil)
            } catch {
                logger.error("Pairing not written: \(error.localizedDescription, privacy: .public)")
                sentences.append(nil)
            }
        }
        return sentences
    }

    /// The sentence as the sheet shows it, or nil for one that isn't a single sentence of the right length, or
    /// leaves out the wine or the dish's ingredients.
    static func checked(_ answer: String, for brief: PairingBrief, language: Language) -> String? {
        var sentence = answer.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”«»-–•")))
        guard (40...260).contains(sentence.count), !sentence.contains("\n") else { return nil }
        // One sentence: no full stop, question or exclamation mark before its end.
        guard !sentence.dropLast().contains(where: { ".!?".contains($0) }) else { return nil }
        let lowered = sentence.lowercased()
        guard lowered.contains(brief.wineName.lowercased()) else { return nil }
        let named = brief.ingredients.filter { lowered.contains($0.lowercased()) }.count
        guard named >= min(2, brief.ingredients.count) else { return nil }
        let wine = brief.wineName.lowercased()
        guard !language.unwanted.contains(where: { !wine.contains($0) && lowered.contains($0) }) else { return nil }
        if sentence.last != "." { sentence += "." }
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    /// The words of the request, in the phone's language, so the model writes in it rather than translating.
    enum Language {
        case portuguese, english

        static var current: Language {
            Bundle.main.preferredLocalizations.first == "pt-BR" ? .portuguese : .english
        }

        var instructions: String {
            switch self {
            case .portuguese:
                """
                Você escreve para amigos que estão começando no vinho. Para cada prato de um jantar, você escreve uma \
                frase única, gostosa de ler, que explica por que o vinho foi escolhido: ele tem o jeito que o paladar \
                deles pede e combina com os ingredientes do prato.
                Use só o vinho, o jeito, a nota e os ingredientes que você recebe, com essas mesmas palavras. Não \
                invente aromas, uvas, lugares, ingredientes nem qualidades. Nada de termos técnicos.
                Escreva em português do Brasil e fale com os convidados como "vocês", sem dizer quantos são.
                Uma frase só, de até 35 palavras, sem ponto de exclamação, sem aspas e sem emoji.
                Exemplos do tom (com outros vinhos e pratos):
                Fresco como o paladar de vocês pede, o Soalheiro combina perfeitamente com o tomate, a burrata e o \
                manjericão da entrada.
                O Chianti tem a fruta madura que vocês gostam e acompanha muito bem o cogumelo e o parmesão do risoto.
                A canela e o creme do pastel de nata realçam o toque doce do Tawny, do jeito que o paladar de vocês pede.
                """
            case .english:
                """
                You write for friends who are new to wine. For each course of a dinner you write one warm, simple \
                sentence on why its wine was picked: it is the way their palates ask for, and it goes with the \
                dish's ingredients.
                Use only the wine, the way it is, the note and the ingredients you are given, in those same words. \
                Never invent an aroma, a grape, a place, an ingredient or a quality. No technical terms.
                Speak to the guests as "you", without saying how many they are.
                One sentence only, at most 35 words, no exclamation marks, no quotation marks, no emoji.
                Examples of the tone (with other wines and dishes):
                Fresh, just as your palates ask, Soalheiro goes beautifully with the tomato, burrata and basil of the \
                starter.
                Chianti has the ripe fruit you love, and it sits perfectly with the mushrooms and parmesan of the risotto.
                The cinnamon and cream of the custard tart bring out the touch of sweetness in Tawny, just as your \
                palates like it.
                """
            }
        }

        func prompt(for brief: PairingBrief) -> String {
            let ingredients = brief.ingredients.joined(separator: ", ")
            switch self {
            case .portuguese:
                let opening = ["pelo jeito do vinho", "pelo nome do vinho", "pelos ingredientes"][brief.index % 3]
                return """
                    Vinho: \(brief.wineName)
                    Etapa: \(brief.courseText), \(brief.dish)
                    O jeito do vinho, como o paladar de vocês pede: \(brief.palate)
                    O que no vinho conversa com o prato: \(brief.note)
                    Ingredientes do prato: \(ingredients)

                    Escreva a frase. Comece \(opening).
                    """
            case .english:
                let opening = ["with the way the wine is", "with the wine's name", "with the ingredients"][brief.index % 3]
                return """
                    Wine: \(brief.wineName)
                    Course: \(brief.courseText), \(brief.dish)
                    The way the wine is, as your palates ask: \(brief.palate)
                    What in the wine meets the dish: \(brief.note)
                    The dish's ingredients: \(ingredients)

                    Write the sentence. Start \(opening).
                    """
            }
        }

        /// Words that show the model left the brief: the examples' wines, and how many the guests are.
        var unwanted: [String] {
            switch self {
            case .portuguese: ["vocês dois", "vocês duas", "soalheiro", "chianti", "tawny", "!"]
            case .english: ["you two", "both of you", "soalheiro", "chianti", "tawny", "!"]
            }
        }
    }
}
