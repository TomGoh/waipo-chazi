import SwiftUI

// MARK: - 大号带文字按钮（清除/撤销/查/写下一个）

enum BigButtonStyle { case accent, gray, danger, outline }

struct BigButton: View {
    let icon: String
    let title: String
    var style: BigButtonStyle = .gray
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 25, weight: .semibold))
                Text(title).font(.system(size: 19, weight: .semibold))
            }
            .frame(maxWidth: .infinity, minHeight: Theme.bigButtonHeight)
            .foregroundStyle(foreground)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner)
                    .stroke(strokeColor, lineWidth: style == .outline ? 2 : 0)
            )
            .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(title)
    }

    private var foreground: Color {
        switch style {
        case .accent: return .white
        case .gray: return Theme.ink
        case .danger: return Theme.clear
        case .outline: return Theme.accent
        }
    }
    private var background: Color {
        switch style {
        case .accent: return Theme.accent
        case .gray: return Theme.buttonFill
        case .danger: return Theme.dangerFill
        case .outline: return .clear
        }
    }
    private var strokeColor: Color { style == .outline ? Theme.accent : .clear }
}

// MARK: - 主朗读按钮（结果页“听”，朗读时脉冲）

struct PrimaryPlayButton: View {
    @EnvironmentObject var tts: TTSService
    let token: String
    var title: String = "听"
    let action: () -> Void

    private var speaking: Bool { tts.speakingTokenId == token }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: speaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 34, weight: .bold))
                Text(title).font(.system(size: 30, weight: .bold))
            }
            .frame(maxWidth: .infinity, minHeight: Theme.primaryPlayHeight)
            .foregroundStyle(.white)
            .background(Theme.accent)
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner)
                    .stroke(Theme.accent.opacity(0.4), lineWidth: speaking ? 9 : 0)
            )
            .scaleEffect(speaking ? 1.03 : 1)
            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: speaking)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("听这个字的读音")
    }
}

// MARK: - 字格（候选 / 同音字），点按朗读，朗读时高亮

struct CharacterCell: View {
    @EnvironmentObject var tts: TTSService
    let char: String
    var subtitle: String? = nil
    var token: String? = nil
    var highlighted: Bool = false
    var size: CGFloat = Theme.homophoneCharacter
    let action: () -> Void

    private var speaking: Bool { token != nil && tts.speakingTokenId == token }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(char)
                    .font(.system(size: size, weight: .medium))
                    .foregroundStyle(Theme.ink)
                if let s = subtitle, !s.isEmpty {
                    Text(s)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(minWidth: Theme.cellSize, minHeight: Theme.cellSize)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: highlighted || speaking ? 3 : 1)
            )
            .overlay(alignment: .topTrailing) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.accent)
                    .padding(5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(char)，点一下听读音")
    }

    private var borderColor: Color {
        if highlighted { return Theme.accent }
        if speaking { return Theme.accent }
        return Theme.cardStroke
    }
}
