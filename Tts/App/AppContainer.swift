import SwiftUI

/// 依赖容器：构建并持有各 Service / 配置，按是否有 ML Kit 选择识别器。
@MainActor
final class AppContainer: ObservableObject {
    let config: AppConfig
    let dictionary: DictionaryServicing
    let tts: TTSService
    let haptics: HapticsService
    let recognizer: HandwritingRecognizer
    let inkModel: InkModelManaging

    init(config: AppConfig = .default) {
        self.config = config
        self.dictionary = DictionaryService(config: config) ?? EmptyDictionary()
        self.tts = TTSService(config: config)
        let h = HapticsService(); h.prepare(); self.haptics = h

        // 识别器：优先用打包的离线 Core ML 模型(CASIA 手写库训练，准确率高)；
        // 模型尚未打包时回退到系统 Vision。两者都完全离线、零流量。
        let coreml = CoreMLHandwritingRecognizer()
        self.recognizer = coreml.isAvailable ? coreml : VisionHandwritingRecognizer()
        self.inkModel = StubInkModelManager()   // 无需下载，跳过首次下载页

        // 在线的 ML Kit 实现保留在 MLKitRecognition.swift（默认不启用，国行+流量原因）。
    }

    func makeWriteViewModel() -> WriteViewModel {
        WriteViewModel(recognizer: recognizer,
                       dictionary: dictionary,
                       tts: tts,
                       haptics: haptics,
                       config: config)
    }
}

/// 字典缺失时的兜底（理论上不会发生；防止崩溃）。
final class EmptyDictionary: DictionaryServicing {
    func lookup(char: String) -> CharacterInfo? { nil }
    func isCommon(char: String) -> Bool { false }
}
