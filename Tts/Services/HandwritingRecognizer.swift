import Foundation

/// 一个笔画采样点。t = 相对该次书写第一个点的毫秒数（ML Kit 用其提升识别）。
struct StrokeSample {
    let x: Float
    let y: Float
    let t: Int
}

/// 手写识别器抽象。返回**按可能性排序**的候选字符串（最佳在前）。
/// 过滤/字典标注交给上层（WriteViewModel）。
protocol HandwritingRecognizer {
    func recognize(strokes: [[StrokeSample]], languageTag: String) async throws -> [String]
}

/// 模型下载/就绪抽象。无 ML Kit 时用 Stub（永远就绪）。
protocol InkModelManaging: AnyObject {
    func isDownloaded() -> Bool
    /// 下载模型；progress 回调 0...1，未知时传 nil。
    func download(progress: @escaping (Double?) -> Void) async throws
}

// MARK: - Stub（无 ML Kit 依赖，便于 M1–M3 在模拟器先跑通整套流程）

/// 假识别器：忽略笔画，返回一组固定候选（含多音字以便演练结果页）。
final class StubHandwritingRecognizer: HandwritingRecognizer {
    func recognize(strokes: [[StrokeSample]], languageTag: String) async throws -> [String] {
        // 故意包含多音字（行/重/长/乐）和单音常用字，用来演练结果页各种情况。
        ["行", "重", "长", "乐", "银", "好", "妈", "你"]
    }
}

final class StubInkModelManager: InkModelManaging {
    func isDownloaded() -> Bool { true }
    func download(progress: @escaping (Double?) -> Void) async throws {}
}
