import Foundation

protocol DictionaryServicing {
    /// 查一个字的完整发音信息；不在库中返回 nil。
    func lookup(char: String) -> CharacterInfo?
    /// 是否常用字（用于过滤识别候选）。
    func isCommon(char: String) -> Bool
}

/// 基于打包的 dictionary.sqlite 的只读字典服务。
final class DictionaryService: DictionaryServicing {
    private let db: SQLiteDB
    private let homophoneLimit = 6
    private let exampleLimit = 2

    /// 从 app bundle 加载 dictionary.sqlite。
    init?(config: AppConfig = .default) {
        guard let url = Bundle.main.url(forResource: "dictionary", withExtension: "sqlite"),
              let db = SQLiteDB(path: url.path) else { return nil }
        self.db = db
    }

    /// 测试用：直接给路径。
    init?(path: String) {
        guard let db = SQLiteDB(path: path) else { return nil }
        self.db = db
    }

    func isCommon(char: String) -> Bool {
        var found = false
        db.query("SELECT 1 FROM characters WHERE char = ? LIMIT 1", [char]) { _ in found = true }
        return found
    }

    func lookup(char: String) -> CharacterInfo? {
        guard char.count == 1 else { return nil }

        var freqRank: Int?
        var exists = false
        db.query("SELECT freq_rank FROM characters WHERE char = ?", [char]) { r in
            exists = true
            freqRank = r.int(0)
        }

        var rows: [(syl: String, disp: String, primary: Bool)] = []
        db.query(
            "SELECT syllable_tone, display, is_primary FROM readings WHERE char = ? ORDER BY is_primary DESC",
            [char]
        ) { r in
            rows.append((r.string(0) ?? "", r.string(1) ?? "", (r.int(2) ?? 0) == 1))
        }

        guard exists || !rows.isEmpty else { return nil }

        var readings: [Reading] = rows.map { rr in
            Reading(
                syllableTone: rr.syl,
                display: rr.disp,
                isPrimary: rr.primary,
                homophones: homophones(syllable: rr.syl, excluding: char),
                examples: examples(char: char, syllable: rr.syl)
            )
        }

        // 适老化：默认只保留主读音 + 有组词佐证的读音，避免生僻读音（如 行 hàng、还 fú）干扰；
        // 但至少保留一个读音。最多展示 3 个，保持结果页清爽（已按主读音在前排序）。
        let trimmed = readings.filter { $0.isPrimary || !$0.examples.isEmpty }
        if !trimmed.isEmpty { readings = trimmed }
        if readings.count > 3 { readings = Array(readings.prefix(3)) }

        return CharacterInfo(char: char, freqRank: freqRank, readings: readings, inDictionary: exists)
    }

    // MARK: - Private

    private func examples(char: String, syllable: String) -> [ExampleWord] {
        var out: [ExampleWord] = []
        db.query(
            "SELECT word, word_pinyin FROM example_words WHERE char = ? AND syllable_tone = ? "
            + "ORDER BY word_freq LIMIT \(exampleLimit)",
            [char, syllable]
        ) { r in
            out.append(ExampleWord(word: r.string(0) ?? "", pinyin: r.string(1) ?? ""))
        }
        return out
    }

    private func homophones(syllable: String, excluding char: String) -> [Homophone] {
        var out: [Homophone] = []
        db.query(
            "SELECT homo_char, homo_freq, homo_example FROM homophones "
            + "WHERE syllable_tone = ? AND homo_char <> ? ORDER BY homo_freq LIMIT \(homophoneLimit)",
            [syllable, char]
        ) { r in
            out.append(Homophone(char: r.string(0) ?? "", freqRank: r.int(1) ?? 0, exampleWord: r.string(2)))
        }
        return out
    }
}
