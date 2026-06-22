import SwiftUI

/// 首次设置：下载手写识别模型（需联网一次，建议由家人协助）。
struct SetupScreen: View {
    @StateObject private var vm: SetupViewModel
    let onReady: () -> Void

    init(inkModel: InkModelManaging, onReady: @escaping () -> Void) {
        _vm = StateObject(wrappedValue: SetupViewModel(inkModel: inkModel))
        self.onReady = onReady
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "hand.draw")
                .font(.system(size: 72))
                .foregroundStyle(Theme.accent)
            Text("正在准备…")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.ink)

            content

            Spacer()
            Text("第一次使用需要联网一次")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg.ignoresSafeArea())
        .task {
            vm.onReady = onReady
            await vm.start()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch vm.phase {
        case .checking, .downloading:
            ProgressView().scaleEffect(1.4).padding(.top, 8)
        case .failed(let msg):
            VStack(spacing: 16) {
                Text(msg)
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                BigButton(icon: "arrow.clockwise", title: "重试", style: .accent) {
                    Task { await vm.retry() }
                }
                .frame(maxWidth: 220)
            }
        case .ready:
            Color.clear.frame(height: 1)
        }
    }
}
