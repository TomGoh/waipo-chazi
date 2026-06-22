import SwiftUI

/// 结果页：超大字 + 大“听”按钮 + 候选切换 + 读音/同音字/组词。
struct ResultScreen: View {
    @ObservedObject var vm: ResultViewModel
    @EnvironmentObject var tts: TTSService
    let onStartOver: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                topBar
                BigCharacterView(char: vm.info.char)

                if !vm.info.inDictionary {
                    Text("这个字不太常用，只能朗读")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }

                PrimaryPlayButton(token: ResultViewModel.Token.main) { vm.playPrimary() }

                CandidateStripView(
                    candidates: vm.alternates,
                    selected: vm.info.char,
                    onSelect: { vm.switchTo($0) }
                )

                readingsContent

                BigButton(icon: "pencil.line", title: "写下一个", style: .accent) {
                    onStartOver()
                }
                .padding(.top, 6)
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .onAppear { vm.playPrimary() }
    }

    private var topBar: some View {
        HStack {
            Button(action: onStartOver) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold))
                    Text("返回").font(.system(size: 19, weight: .semibold))
                }
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
            }
            Spacer()
        }
    }

    @ViewBuilder
    private var readingsContent: some View {
        if vm.info.readings.count <= 1 {
            if let r = vm.info.primaryReading {
                ExampleWordsView(reading: r) { word in
                    vm.play(word: word, tokenId: "word-\(word.word)")
                }
                HomophoneRowView(homophones: r.homophones) { vm.play(homophone: $0) }
            }
        } else {
            VStack(spacing: 16) {
                Text("这个字有几种读法")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(vm.info.readings) { r in
                    ReadingSectionView(
                        reading: r,
                        fallbackChar: vm.info.char,
                        onPlayReading: { vm.play(reading: r) },
                        onPlayHomophone: { vm.play(homophone: $0) }
                    )
                }
            }
        }
    }
}

/// 超大居中汉字。
struct BigCharacterView: View {
    let char: String
    var body: some View {
        Text(char)
            .font(.system(size: Theme.heroCharacter, weight: .regular))
            .foregroundStyle(Theme.ink)
            .minimumScaleFactor(0.4)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("写出来的字")
    }
}

/// 候选切换条：点别的字即切换并自动朗读（靠“听”辨字）。
struct CandidateStripView: View {
    let candidates: [Candidate]
    let selected: String
    let onSelect: (Candidate) -> Void

    var body: some View {
        if candidates.count > 1 {
            VStack(alignment: .leading, spacing: 6) {
                Text("不是这个字？点下面的字听一听")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(candidates) { c in
                            CharacterCell(
                                char: c.char,
                                highlighted: c.char == selected,
                                size: Theme.candidateCharacter,
                                action: { onSelect(c) }
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}
