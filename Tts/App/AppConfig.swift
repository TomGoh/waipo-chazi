import Foundation

/// 全局配置中心：方言 / 字形 / 设备。
/// 全 app 唯一放这些选择的地方，其余代码从这里派生，便于日后扩展粤语/繁体/iPad。
/// v1 锁定：普通话 + 简体 + iPhone。
struct AppConfig {
    enum Dialect { case mandarin, cantonese, taiwan }
    enum Script { case simplified, traditional }
    enum TargetDevice { case iPhone, iPad }

    var dialect: Dialect = .mandarin
    var script: Script = .simplified
    var device: TargetDevice = .iPhone

    /// ML Kit Digital Ink 语言标签
    var inkLanguageTag: String {
        switch script {
        case .simplified: return "zh-Hans"
        case .traditional: return "zh-Hant"
        }
    }

    /// AVSpeechSynthesisVoice 语言
    var ttsVoiceLanguage: String {
        switch dialect {
        case .mandarin: return "zh-CN"
        case .cantonese: return "zh-HK"
        case .taiwan: return "zh-TW"
        }
    }

    static let `default` = AppConfig()
}
