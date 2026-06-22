import SwiftUI
import UIKit

/// 连接 SwiftUI 与底层手写 UIView 的控制器。WriteViewModel 持有它。
final class CanvasController {
    fileprivate weak var view: StrokeCanvasUIView?
    var onStrokeEnded: () -> Void = {}

    func clear() { view?.clearAll() }
    func undo() { view?.undoLast() }
    func currentStrokes() -> [[StrokeSample]] { view?.exportStrokes() ?? [] }
    var isEmpty: Bool { view?.isEmpty ?? true }
}

/// 大号手写画布：捕获带时间戳的笔画（含 coalesced touches），自绘粗墨迹 + 淡米字格。
final class StrokeCanvasUIView: UIView {
    private struct TimedPoint { let p: CGPoint; let t: TimeInterval }

    private var strokes: [[TimedPoint]] = []
    private var current: [TimedPoint] = []
    private var globalStart: TimeInterval?

    var onStrokeEnded: () -> Void = {}

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        backgroundColor = .white
        isMultipleTouchEnabled = false
        layer.cornerRadius = Theme.corner
        layer.borderWidth = 3
        layer.borderColor = UIColor(white: 0.85, alpha: 1).cgColor
        clipsToBounds = true
        contentMode = .redraw
    }

    var isEmpty: Bool { strokes.isEmpty && current.isEmpty }

    // MARK: 触摸

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        if globalStart == nil { globalStart = t.timestamp }
        current = [TimedPoint(p: t.location(in: self), t: t.timestamp)]
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        let coalesced = event?.coalescedTouches(for: t) ?? [t]
        for ct in coalesced {
            current.append(TimedPoint(p: ct.location(in: self), t: ct.timestamp))
        }
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finishStroke() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finishStroke() }

    private func finishStroke() {
        if current.count == 1 {  // 点一下也算一笔
            let p = current[0]
            current.append(TimedPoint(p: CGPoint(x: p.p.x + 0.5, y: p.p.y + 0.5), t: p.t))
        }
        if !current.isEmpty { strokes.append(current) }
        current = []
        setNeedsDisplay()
        onStrokeEnded()
    }

    // MARK: 命令

    func clearAll() { strokes = []; current = []; globalStart = nil; setNeedsDisplay() }
    func undoLast() { if !strokes.isEmpty { strokes.removeLast() }; setNeedsDisplay() }

    /// 导出为 ML Kit 需要的笔画（t = 相对整次书写第一点的毫秒）。
    func exportStrokes() -> [[StrokeSample]] {
        let start = globalStart ?? 0
        return strokes.map { s in
            s.map { tp in
                StrokeSample(x: Float(tp.p.x), y: Float(tp.p.y), t: Int((tp.t - start) * 1000))
            }
        }
    }

    // MARK: 绘制

    override func draw(_ rect: CGRect) {
        // 淡米字格，辅助居中
        UIColor(white: 0.93, alpha: 1).setStroke()
        let grid = UIBezierPath()
        grid.move(to: CGPoint(x: rect.midX, y: 0)); grid.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        grid.move(to: CGPoint(x: 0, y: rect.midY)); grid.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        grid.move(to: .zero); grid.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        grid.move(to: CGPoint(x: rect.maxX, y: 0)); grid.addLine(to: CGPoint(x: 0, y: rect.maxY))
        grid.lineWidth = 1
        grid.stroke()

        // 墨迹
        UIColor(white: 0.10, alpha: 1).setStroke()
        for stroke in strokes + [current] {
            guard stroke.count > 1 else { continue }
            let path = UIBezierPath()
            path.lineWidth = 14
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: stroke[0].p)
            for tp in stroke.dropFirst() { path.addLine(to: tp.p) }
            path.stroke()
        }
    }
}

/// SwiftUI 包装。
struct StrokeCanvasView: UIViewRepresentable {
    let controller: CanvasController

    func makeUIView(context: Context) -> StrokeCanvasUIView {
        let v = StrokeCanvasUIView()
        v.onStrokeEnded = { [controller] in controller.onStrokeEnded() }
        controller.view = v
        return v
    }

    func updateUIView(_ uiView: StrokeCanvasUIView, context: Context) {}
}
