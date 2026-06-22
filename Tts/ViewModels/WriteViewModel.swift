import SwiftUI

/// 写字页逻辑：捕获笔画 → 用户点「查」才识别 → 构建候选 → 进入结果页。
/// 不自动识别：老人写字慢、会停顿，必须由用户主动点「查」。
@MainActor
final class WriteViewModel: ObservableObject {
    @Published var candidates: [Candidate] = []
    @Published var isRecognizing = false
    @Published var hasStrokes = false
    @Published var noResult = false
    @Published var presentedResult: ResultViewModel?

    let canvas = CanvasController()

    private let recognizer: HandwritingRecognizer
    private let dictionary: DictionaryServicing
    private let tts: TTSService
    private let haptics: HapticsService
    private let config: AppConfig

    init(recognizer: HandwritingRecognizer,
         dictionary: DictionaryServicing,
         tts: TTSService,
         haptics: HapticsService,
         config: AppConfig) {
        self.recognizer = recognizer
        self.dictionary = dictionary
        self.tts = tts
        self.haptics = haptics
        self.config = config
        canvas.onStrokeEnded = { [weak self] in self?.handleStrokeChanged() }
    }

    private func handleStrokeChanged() {
        hasStrokes = !canvas.isEmpty
        noResult = false
        haptics.tap()
        // 不自动识别——等用户点「查」。
    }

    func clear() {
        canvas.clear()
        hasStrokes = false
        candidates = []
        noResult = false
        haptics.tap()
    }

    func undo() {
        canvas.undo()
        hasStrokes = !canvas.isEmpty
        candidates = []
        noResult = false
        haptics.tap()
    }

    /// 用户点「查」时识别。
    func recognizeNow() async {
        let strokes = canvas.currentStrokes()
        guard !strokes.isEmpty else { return }
        isRecognizing = true
        defer { isRecognizing = false }
        do {
            let raw = try await recognizer.recognize(strokes: strokes, languageTag: config.inkLanguageTag)
            let built = buildCandidates(raw)
            candidates = built
            if let best = built.first {
                noResult = false
                haptics.success()
                present(best)
            } else {
                noResult = true
                haptics.warn()
            }
        } catch {
            noResult = true
            haptics.warn()
        }
    }

    private func present(_ c: Candidate) {
        presentedResult = ResultViewModel(
            initialChar: c.char,
            alternates: candidates,
            dictionary: dictionary,
            tts: tts,
            haptics: haptics
        )
    }

    /// 结果页「写下一个」：关闭并清空画布。
    func startOver() {
        tts.stop()
        presentedResult = nil
        clear()
    }

    private func buildCandidates(_ raw: [String]) -> [Candidate] {
        var seen = Set<String>()
        var list: [Candidate] = []
        for s in raw {
            guard s.count == 1, let scalar = s.unicodeScalars.first, Self.isHan(scalar) else { continue }
            guard !seen.contains(s) else { continue }
            seen.insert(s)
            list.append(Candidate(char: s, rank: list.count, inDictionary: dictionary.isCommon(char: s)))
            if list.count >= 6 { break }
        }
        return list.enumerated()
            .sorted { a, b in
                if a.element.inDictionary != b.element.inDictionary { return a.element.inDictionary }
                return a.offset < b.offset
            }
            .map { $0.element }
    }

    private static func isHan(_ s: Unicode.Scalar) -> Bool {
        (0x4E00...0x9FFF).contains(s.value) || (0x3400...0x4DBF).contains(s.value)
    }
}
