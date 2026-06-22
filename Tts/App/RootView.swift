import SwiftUI

/// 路由：模型未就绪 → 设置页；就绪 → 写字页。
struct RootView: View {
    let container: AppContainer
    @State private var ready: Bool

    init(container: AppContainer) {
        self.container = container
        _ready = State(initialValue: container.inkModel.isDownloaded())
    }

    var body: some View {
        Group {
            if ready {
                WriteScreen(vm: container.makeWriteViewModel())
            } else {
                SetupScreen(inkModel: container.inkModel) {
                    withAnimation { ready = true }
                }
            }
        }
    }
}
