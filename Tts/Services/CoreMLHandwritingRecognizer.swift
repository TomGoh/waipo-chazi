import Foundation
import CoreML
import CoreGraphics

/// 离线手写识别（打包的 Core ML 模型，CASIA HWDB1.1 训练，3755 类）。
/// 完全本地、零流量、国行可用。用通用 MLModel API 加载，模型缺失时 isAvailable=false（上层回退到 Vision）。
final class CoreMLHandwritingRecognizer: HandwritingRecognizer {
    private let model: MLModel?
    private let side = 64
    private let inputName = "image"
    private let probsKey = "classLabel_probs"

    init() {
        if let url = Bundle.main.url(forResource: "HCCR", withExtension: "mlmodelc"),
           let m = try? MLModel(contentsOf: url) {
            self.model = m
        } else {
            self.model = nil
        }
    }

    var isAvailable: Bool { model != nil }

    func recognize(strokes: [[StrokeSample]], languageTag: String) async throws -> [String] {
        guard let model, let arr = makeInput(strokes: strokes) else { return [] }
        let provider = try MLDictionaryFeatureProvider(
            dictionary: [inputName: MLFeatureValue(multiArray: arr)])
        let out = try model.prediction(from: provider)
        if let probs = out.featureValue(for: probsKey)?.dictionaryValue as? [String: Double] {
            return probs.sorted { $0.value > $1.value }.prefix(12).map { $0.key }
        }
        if let label = out.featureValue(for: "classLabel")?.stringValue {
            return [label]
        }
        return []
    }

    // 渲染 + 归一化为 [1,1,64,64] (墨=1 底=0)，与训练预处理一致。
    private func makeInput(strokes: [[StrokeSample]]) -> MLMultiArray? {
        guard let gray = renderGray(strokes: strokes) else { return nil }
        guard let arr = try? MLMultiArray(
            shape: [1, 1, NSNumber(value: side), NSNumber(value: side)], dataType: .float32)
        else { return nil }
        let ptr = arr.dataPointer.bindMemory(to: Float32.self, capacity: side * side)
        for i in 0..<(side * side) {
            ptr[i] = 1.0 - Float32(gray[i]) / 255.0
        }
        return arr
    }

    /// 笔画 -> side×side 灰度 (黑墨白底, 包围盒居中留白)。返回行主序 uint8 (row0=上)。
    private func renderGray(strokes: [[StrokeSample]]) -> [UInt8]? {
        let pts = strokes.flatMap { $0 }
        guard pts.count >= 2 else { return nil }
        var minX = Float.greatestFiniteMagnitude, minY = Float.greatestFiniteMagnitude
        var maxX = -Float.greatestFiniteMagnitude, maxY = -Float.greatestFiniteMagnitude
        for p in pts {
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minY = min(minY, p.y); maxY = max(maxY, p.y)
        }
        let w = max(maxX - minX, 1), h = max(maxY - minY, 1)
        let pad: CGFloat = 4   // 与训练预处理 (build_dataset PAD=4, 长边=56) 对齐
        let target = CGFloat(side) - 2 * pad
        let scale = target / CGFloat(max(w, h))
        let offX = (CGFloat(side) - CGFloat(w) * scale) / 2 - CGFloat(minX) * scale
        let offY = (CGFloat(side) - CGFloat(h) * scale) / 2 - CGFloat(minY) * scale

        let cs = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                  bytesPerRow: side, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        // 翻转 CTM，使 UIKit 坐标(y 向下)渲染出的字在内存里是正立的(row0=字的顶部)，与训练一致。
        ctx.translateBy(x: 0, y: CGFloat(side))
        ctx.scaleBy(x: 1, y: -1)

        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
        ctx.setStrokeColor(gray: 0, alpha: 1)
        ctx.setLineWidth(max(2.5, CGFloat(side) / 20))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for stroke in strokes where stroke.count > 1 {
            ctx.beginPath()
            let f = stroke[0]
            ctx.move(to: CGPoint(x: CGFloat(f.x) * scale + offX, y: CGFloat(f.y) * scale + offY))
            for s in stroke.dropFirst() {
                ctx.addLine(to: CGPoint(x: CGFloat(s.x) * scale + offX, y: CGFloat(s.y) * scale + offY))
            }
            ctx.strokePath()
        }
        guard let data = ctx.data else { return nil }
        let buf = data.bindMemory(to: UInt8.self, capacity: side * side)
        return Array(UnsafeBufferPointer(start: buf, count: side * side))
    }
}
