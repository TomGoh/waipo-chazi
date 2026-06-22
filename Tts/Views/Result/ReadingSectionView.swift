import SwiftUI

/// 多音字：每个读音一张卡片 —— 代表词 + 朗读按钮 + 该读音的同音字。
struct ReadingSectionView: View {
    @EnvironmentObject var tts: TTSService
    let reading: Reading
    let fallbackChar: String
    let onPlayReading: () -> Void
    let onPlayHomophone: (Homophone) -> Void

    private var token: String { ResultViewModel.Token.reading(reading) }
    private var speaking: Bool { tts.speakingTokenId == token }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(reading.anchorWord ?? fallbackChar)
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(reading.display)
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onPlayReading) {
                    Image(systemName: speaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(Theme.accent)
                        .clipShape(Circle())
                        .scaleEffect(speaking ? 1.06 : 1)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: speaking)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("听这种读法")
            }

            HomophoneRowView(homophones: reading.homophones, onTap: onPlayHomophone)
        }
        .padding(16)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).stroke(Theme.cardStroke, lineWidth: 1))
    }
}

/// 同音字横排。
struct HomophoneRowView: View {
    let homophones: [Homophone]
    let onTap: (Homophone) -> Void

    var body: some View {
        if !homophones.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("读音一样的字")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(homophones) { h in
                            CharacterCell(
                                char: h.char,
                                subtitle: h.exampleWord,
                                token: ResultViewModel.Token.homophone(h),
                                action: { onTap(h) }
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

/// 组词（语境），单音字时直接显示在主按钮下方。
struct ExampleWordsView: View {
    let reading: Reading
    let onPlay: (ExampleWord) -> Void

    var body: some View {
        if !reading.examples.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("用这个字组的词")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(reading.examples) { w in
                        WordChip(word: w, onPlay: { onPlay(w) })
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

/// 词卡：词 + 拼音 + 喇叭。
struct WordChip: View {
    @EnvironmentObject var tts: TTSService
    let word: ExampleWord
    let onPlay: () -> Void

    private var token: String { "word-\(word.word)" }
    private var speaking: Bool { tts.speakingTokenId == token }

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(word.word).font(.system(size: 26, weight: .medium)).foregroundStyle(Theme.ink)
                    Text(word.pinyin).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Image(systemName: speaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(speaking ? Theme.accent : Theme.cardStroke, lineWidth: speaking ? 3 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(word.word)，点一下听")
    }
}
