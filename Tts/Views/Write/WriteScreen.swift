import SwiftUI

/// 主页：大画布写字 → 自动识别 → 弹出结果页。
struct WriteScreen: View {
    @EnvironmentObject var container: AppContainer
    @EnvironmentObject var tts: TTSService
    @StateObject private var vm: WriteViewModel
    @State private var showAbout = false

    init(vm: @autoclosure @escaping () -> WriteViewModel) {
        _vm = StateObject(wrappedValue: vm())
    }

    var body: some View {
        VStack(spacing: 14) {
            header
            canvas
            statusLine
            controls
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg.ignoresSafeArea())
        .fullScreenCover(item: $vm.presentedResult) { rvm in
            ResultScreen(vm: rvm, onStartOver: { vm.startOver() })
                .environmentObject(container)
                .environmentObject(tts)
        }
        .sheet(isPresented: $showAbout) {
            AboutScreen().environmentObject(tts)
        }
    }

    private var header: some View {
        HStack {
            Text("写一个字")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.ink)
            Spacer()
            Button { showAbout = true } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("关于")
        }
    }

    private var canvas: some View {
        // 用透明方块约束出正方形，再把手写画布铺满，布局最稳。
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 400)
            .overlay { StrokeCanvasView(controller: vm.canvas) }
            .overlay {
                if !vm.hasStrokes {
                    Text("用手指在这里写一个字")
                        .font(.system(size: 20))
                        .foregroundStyle(Color(white: 0.7))
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if vm.isRecognizing {
                    ProgressView()
                        .scaleEffect(1.6)
                        .padding(20)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            .frame(maxWidth: .infinity)
    }

    // 没认出来时的友好提示（占位高度固定，避免布局跳动）
    private var statusLine: some View {
        Group {
            if vm.noResult && !vm.isRecognizing {
                Text("没认出来 🤔 写大一点、慢一点，再点「查」试试")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.warn)
                    .multilineTextAlignment(.center)
            } else {
                Color.clear
            }
        }
        .frame(height: 30)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                BigButton(icon: "trash", title: "清除", style: .danger, enabled: vm.hasStrokes) {
                    vm.clear()
                }
                BigButton(icon: "arrow.uturn.backward", title: "撤销", style: .gray, enabled: vm.hasStrokes) {
                    vm.undo()
                }
            }
            // 写好了点这个大按钮才识别（不自动识别，老人按自己节奏写）
            Button { Task { await vm.recognizeNow() } } label: {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass").font(.system(size: 26, weight: .bold))
                    Text("查一查").font(.system(size: 27, weight: .bold))
                }
                .frame(maxWidth: .infinity, minHeight: Theme.primaryPlayHeight)
                .foregroundStyle(.white)
                .background(Theme.accent)
                .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
                .opacity(vm.hasStrokes ? 1 : 0.4)
            }
            .buttonStyle(.plain)
            .disabled(!vm.hasStrokes)
            .accessibilityLabel("查一查这个字怎么读")
        }
    }
}
