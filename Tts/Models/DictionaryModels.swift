import Foundation

/// 一个汉字的完整发音信息。
struct CharacterInfo: Identifiable, Hashable {
    let char: String
    let freqRank: Int?
    let readings: [Reading]          // 1..n，主读音在前
    var id: String { char }
    var primaryReading: Reading? { readings.first }
    var isPolyphonic: Bool { readings.count > 1 }
    /// 是否在常用字库中（信息齐全）。
    let inDictionary: Bool
}

/// 一个读音。
struct Reading: Identifiable, Hashable {
    let syllableTone: String   // 归一化音节键，如 "xing2"（轻声以 5 结尾）
    let display: String        // 带调号拼音 "xíng"（仅作次要提示）
    let isPrimary: Bool
    let homophones: [Homophone]
    let examples: [ExampleWord]
    var id: String { syllableTone }
    var isNeutralTone: Bool { syllableTone.hasSuffix("5") }
    /// 用于 TTS 消歧的代表词（多音字朗读该词而非裸字）。
    var anchorWord: String? { examples.first?.word }
}

/// 同音字（外婆可能认得的、同样读音的常用字）。
struct Homophone: Identifiable, Hashable {
    let char: String
    let freqRank: Int
    let exampleWord: String?   // 该字的一个常用组词，帮助辨认
    var id: String { char }
}

/// 组词（语境用，也用于多音字消歧朗读）。
struct ExampleWord: Identifiable, Hashable {
    let word: String
    let pinyin: String         // 带调号，如 "yín háng"
    var id: String { word }
}
