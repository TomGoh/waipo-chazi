import UIKit

/// 触感反馈：每次点击都给老人即时确认。
final class HapticsService {
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let notify = UINotificationFeedbackGenerator()

    func prepare() {
        light.prepare()
        notify.prepare()
    }

    func tap() { light.impactOccurred() }
    func success() { notify.notificationOccurred(.success) }
    func warn() { notify.notificationOccurred(.warning) }
}
