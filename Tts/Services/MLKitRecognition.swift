// ML Kit 真实现。整个文件用 canImport 守卫：
// 未 `pod install`（无 MLKitDigitalInkRecognition 模块）时本文件为空，
// 项目仍可用 Stub 识别器编译运行（见 AppContainer）。
#if canImport(MLKitDigitalInkRecognition)
import Foundation
import MLKitDigitalInkRecognition

/// 把捕获的笔画交给 ML Kit Digital Ink 识别，返回排序候选。
/// 注意：iOS 上候选无置信分数，按数组顺序排名。
final class MLKitHandwritingRecognizer: HandwritingRecognizer {
    private let modelManager: MLKitInkModelManager

    init(modelManager: MLKitInkModelManager) {
        self.modelManager = modelManager
    }

    func recognize(strokes: [[StrokeSample]], languageTag: String) async throws -> [String] {
        let recognizer = try modelManager.recognizer(for: languageTag)
        let mlStrokes: [Stroke] = strokes.map { samples in
            Stroke(points: samples.map { StrokePoint(x: $0.x, y: $0.y, t: $0.t) })
        }
        let ink = Ink(strokes: mlStrokes)

        return try await withCheckedThrowingContinuation { cont in
            recognizer.recognize(ink: ink) { result, error in
                if let error = error {
                    cont.resume(throwing: error)
                    return
                }
                let texts = result?.candidates.map { $0.text } ?? []
                cont.resume(returning: texts)
            }
        }
    }
}

/// 负责 ML Kit 模型的下载与状态，并提供已配置的识别器。
final class MLKitInkModelManager: InkModelManaging {
    private let languageTag: String
    private let manager = ModelManager.modelManager()

    init(languageTag: String) {
        self.languageTag = languageTag
    }

    private func model(for tag: String) -> DigitalInkRecognitionModel? {
        guard let id = DigitalInkRecognitionModelIdentifier(forLanguageTag: tag) else { return nil }
        return DigitalInkRecognitionModel(modelIdentifier: id)
    }

    func isDownloaded() -> Bool {
        guard let m = model(for: languageTag) else { return false }
        return manager.isModelDownloaded(m)
    }

    func download(progress: @escaping (Double?) -> Void) async throws {
        guard let m = model(for: languageTag) else {
            throw NSError(domain: "MLKit", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "不支持的语言: \(languageTag)"])
        }
        if manager.isModelDownloaded(m) { progress(1); return }
        let conditions = ModelDownloadConditions(allowsCellularAccess: true,
                                                 allowsBackgroundDownloading: true)
        progress(nil)  // 进度不可知，显示不确定状态
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            var token: NSObjectProtocol?
            var failToken: NSObjectProtocol?
            func cleanup() {
                if let t = token { NotificationCenter.default.removeObserver(t) }
                if let t = failToken { NotificationCenter.default.removeObserver(t) }
            }
            token = NotificationCenter.default.addObserver(
                forName: .mlkitModelDownloadDidSucceed, object: nil, queue: .main) { _ in
                cleanup(); progress(1); cont.resume()
            }
            failToken = NotificationCenter.default.addObserver(
                forName: .mlkitModelDownloadDidFail, object: nil, queue: .main) { _ in
                cleanup()
                cont.resume(throwing: NSError(
                    domain: "MLKit", code: -2,
                    userInfo: [NSLocalizedDescriptionKey: "模型下载失败，请连接网络后重试"]))
            }
            manager.download(m, conditions: conditions)
        }
    }

    func recognizer(for tag: String) throws -> DigitalInkRecognizer {
        guard let m = model(for: tag) else {
            throw NSError(domain: "MLKit", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "不支持的语言: \(tag)"])
        }
        let options = DigitalInkRecognizerOptions(model: m)
        return DigitalInkRecognizer.digitalInkRecognizer(options: options)
    }
}
#endif
