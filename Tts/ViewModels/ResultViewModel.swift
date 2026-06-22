import SwiftUI

/// 结果页逻辑：展示选中字的发音；切换候选即重查并自动朗读（靠“听”辨字）。
@MainActor
final class ResultViewModel: ObservableObject, Identifiable {
    @Published private(set) var info: CharacterInfo
    @Published private(set) var alternates: [Candidate]

    private let dictionary: DictionaryServicing
    private let tts: TTSService
    private let haptics: HapticsService

    // 稳定 id：切换候选只改 info，不让 fullScreenCover 误判为新弹窗。
    nonisolated let id = UUID()

    init(initialChar: String,
         alternates: [Candidate],
         dictionary: DictionaryServicing,
         tts: TTSService,
         haptics: HapticsService) {
        self.dictionary = dictionary
        self.tts = tts
        self.haptics = haptics
        self.alternates = alternates
        self.info = Self.load(initialChar, dictionary)
    }

    private static func load(_ char: String, _ dict: DictionaryServicing) -> CharacterInfo {
        dict.lookup(char: char)
            ?? CharacterInfo(char: char, freqRank: nil, readings: [], inDictionary: false)
    }

    // MARK: - 切换候选

    func switchTo(_ c: Candidate) {
        guard c.char != info.char else { playPrimary(); return }
        haptics.tap()
        info = Self.load(c.char, dictionary)
        playPrimary()
    }

    // MARK: - 朗读

    /// 主按钮：读主读音（多音字主读音读字即可）。
    func playPrimary() {
        if let r = info.primaryReading {
            tts.speak(reading: r, of: info.char, tokenId: Token.main)
        } else {
            tts.speak(char: info.char, tokenId: Token.main)
        }
    }

    func play(reading r: Reading) {
        tts.speak(reading: r, of: info.char, tokenId: Token.reading(r))
    }

    func play(homophone h: Homophone) {
        haptics.tap()
        tts.speak(char: h.char, tokenId: Token.homophone(h))
    }

    func play(word: ExampleWord, tokenId: String) {
        tts.speak(word: word.word, tokenId: tokenId)
    }

    // MARK: - Token 命名（与 PlayButton 的 pulse 对应）

    enum Token {
        static let main = "main"
        static func reading(_ r: Reading) -> String { "reading-\(r.syllableTone)" }
        static func homophone(_ h: Homophone) -> String { "homo-\(h.char)" }
    }
}
