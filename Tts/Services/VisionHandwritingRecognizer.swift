import Foundation
import Vision
import UIKit

/// 完全离线的手写识别：用系统 Vision（iOS 自带模型，**零流量、零体积、无第三方依赖**）。
/// 思路：把笔画渲染成居中、留白、高对比的黑字白底位图，再用 VNRecognizeTextRequest 识别，
/// 取每个结果的 topCandidates 作为排序候选（上层再过滤为单个汉字）。
final class VisionHandwritingRecognizer: HandwritingRecognizer {
    private let side: CGFloat = 320      // 渲染画布边长
    private let pad: CGFloat = 40        // 四周留白，OCR 对居中留白更友好
    private let lineWidth: CGFloat = 18

    func recognize(strokes: [[StrokeSample]], languageTag: String) async throws -> [String] {
        let side = self.side, pad = self.pad, lineWidth = self.lineWidth
        // 渲染 + 识别全部放到后台闭包内完成，不跨并发边界捕获 Vision 的非 Sendable 对象。
        return try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let image = Self.renderImage(strokes: strokes, side: side, pad: pad, lineWidth: lineWidth) else {
                    cont.resume(returning: [])
                    return
                }
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = false       // 单字，不要语言模型纠正
                request.recognitionLanguages = [languageTag] // "zh-Hans"
                request.minimumTextHeight = 0.2              // 单个大字占比高
                let handler = VNImageRequestHandler(cgImage: image, options: [:])
                do {
                    try handler.perform([request])
                    var out: [String] = []
                    for obs in request.results ?? [] {
                        for cand in obs.topCandidates(10) {
                            // 一个观测里可能是多字串；逐字拆开，保留顺序。
                            out.append(contentsOf: cand.string.map(String.init))
                        }
                    }
                    cont.resume(returning: out)
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    /// 把笔画按包围盒缩放、居中渲染到 side×side 的黑字白底图。
    private static func renderImage(strokes: [[StrokeSample]], side: CGFloat, pad: CGFloat, lineWidth: CGFloat) -> CGImage? {
        let pts = strokes.flatMap { $0 }
        guard pts.count >= 2 else { return nil }

        var minX = CGFloat.greatestFiniteMagnitude, minY = CGFloat.greatestFiniteMagnitude
        var maxX = -CGFloat.greatestFiniteMagnitude, maxY = -CGFloat.greatestFiniteMagnitude
        for p in pts {
            minX = min(minX, CGFloat(p.x)); maxX = max(maxX, CGFloat(p.x))
            minY = min(minY, CGFloat(p.y)); maxY = max(maxY, CGFloat(p.y))
        }
        let w = max(maxX - minX, 1), h = max(maxY - minY, 1)
        let scale = (side - 2 * pad) / max(w, h)
        let offX = (side - w * scale) / 2 - minX * scale
        let offY = (side - h * scale) / 2 - minY * scale

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: side, height: side))
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineWidth(lineWidth)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            for stroke in strokes where stroke.count > 1 {
                cg.beginPath()
                let f = stroke[0]
                cg.move(to: CGPoint(x: CGFloat(f.x) * scale + offX, y: CGFloat(f.y) * scale + offY))
                for s in stroke.dropFirst() {
                    cg.addLine(to: CGPoint(x: CGFloat(s.x) * scale + offX, y: CGFloat(s.y) * scale + offY))
                }
                cg.strokePath()
            }
        }
        return image.cgImage
    }
}
