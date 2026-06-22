import SwiftUI

/// 首次设置：下载手写识别模型（ML Kit 首次需联网；Stub 下永远就绪）。
@MainActor
final class SetupViewModel: ObservableObject {
    enum Phase: Equatable {
        case checking
        case downloading(Double?)   // nil = 进度未知
        case ready
        case failed(String)
    }

    @Published var phase: Phase = .checking

    private let inkModel: InkModelManaging
    var onReady: () -> Void = {}

    init(inkModel: InkModelManaging) {
        self.inkModel = inkModel
    }

    func start() async {
        if inkModel.isDownloaded() {
            phase = .ready
            onReady()
            return
        }
        await download()
    }

    func retry() async {
        phase = .checking
        await download()
    }

    private func download() async {
        phase = .downloading(nil)
        do {
            try await inkModel.download { [weak self] p in
                Task { @MainActor in self?.phase = .downloading(p) }
            }
            phase = .ready
            onReady()
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
