import Foundation

/// 一个手写识别候选字。
/// 注意：iOS 上 ML Kit 文本识别候选无置信分数，按返回数组顺序排名（rank 0 = 最佳）。
struct Candidate: Identifiable, Hashable {
    let char: String
    let rank: Int
    let inDictionary: Bool   // 是否在常用字库中（用于排序/过滤）
    var id: String { char }
}
