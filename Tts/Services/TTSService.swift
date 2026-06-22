import Foundation
import AVFoundation

/// 朗读服务。多音字感知：非主读音用其组词消歧，避免读错。
/// `speakingTokenId` 让每个播放按钮（主按钮/各读音/各同音字）只在自己朗读时显示脉冲。
@MainActor
final class TTSService: NSObject, ObservableObject {
    @Published private(set) var speakingTokenId: String?
    private var pendingRepeat: (text: String, token: String)?   // 第一遍后待念的第二遍

    private let synthesizer = AVSpeechSynthesizer()
    private let voiceLanguage: String
    // 动态选取：用户下载了增强版语音后，无需重启 app 即可用上
    private var voice: AVSpeechSynthesisVoice? { TTSService.bestVoice(language: voiceLanguage) }
    private let rate: Float = 0.27        // 0.0–1.0，默认 ~0.5；更慢，方便老人听清
    private let preDelay: TimeInterval = 0.15
    private let repeatGap: TimeInterval = 1.5   // 念两遍之间的停顿

    init(config: AppConfig = .default) {
        self.voiceLanguage = config.ttsVoiceLanguage
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    /// 是否选到了较高音质语音（否则可在 UI 提示去设置里下载增强版语音）。
    var hasEnhancedVoice: Bool {
        guard let q = voice?.quality else { return false }
        return q == .enhanced || q == .premium
    }

    // MARK: - 公开朗读接口

    /// 朗读某读音：主读音直接读字（最直接）；非主读音读其组词以强制正确读音。
    func speak(reading: Reading, of char: String, tokenId: String) {
        let text = reading.isPrimary ? char : (reading.anchorWord ?? char)
        speakRaw(text, tokenId: tokenId)
    }

    func speak(char: String, tokenId: String) { speakRaw(char, tokenId: tokenId) }
    func speak(word: String, tokenId: String) { speakRaw(word, tokenId: tokenId) }

    func stop() {
        pendingRepeat = nil
        synthesizer.stopSpeaking(at: .immediate)
        speakingTokenId = nil
    }

    // MARK: - 内部

    private func speakRaw(_ text: String, tokenId: String) {
        guard !text.isEmpty else { return }
        pendingRepeat = nil
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(true)
        speakingTokenId = tokenId
        pendingRepeat = (text, tokenId)   // 第一遍念完后，等 repeatGap 再念第二遍
        speakOnce(text)
    }

    private func speakOnce(_ text: String) {
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = rate
        u.pitchMultiplier = 1.0
        u.volume = 1.0
        u.preUtteranceDelay = preDelay
        synthesizer.speak(u)
    }

    /// 一遍念完时调用：若还有第二遍待念，等 repeatGap 后再念；否则停脉冲。
    private func onUtteranceFinished() {
        if let pr = pendingRepeat {
            pendingRepeat = nil
            let token = pr.token
            let text = pr.text
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(self.repeatGap * 1_000_000_000))
                if self.speakingTokenId == token {   // 期间没被新朗读打断
                    self.speakOnce(text)
                }
            }
        } else {
            speakingTokenId = nil
        }
    }

    private func configureAudioSession() {
        // .playback 让静音键拨到静音时也能出声（外婆未必会拨开关）。
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    }

    private static func bestVoice(language: String) -> AVSpeechSynthesisVoice? {
        let lang = language.lowercased()
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix(lang)
        }
        func rank(_ q: AVSpeechSynthesisVoiceQuality) -> Int {
            switch q {
            case .premium: return 0
            case .enhanced: return 1
            default: return 2
            }
        }
        return voices.min { rank($0.quality) < rank($1.quality) }
            ?? AVSpeechSynthesisVoice(language: language)
    }
}

extension TTSService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onUtteranceFinished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        // 取消由 stop()/新朗读处理，这里不动 token
    }
}
