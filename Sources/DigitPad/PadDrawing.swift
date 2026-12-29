import CoreGraphics

/// Each stroke is a separate polyline in the unit square, with the origin at the top left.
struct PadDrawing<Value> {
    private(set) var path: CGPath = CGMutablePath()
    private(set) var strokes: [[CGPoint]] = []
    private(set) var prediction: Value?

    /// A valid stroke can be part of a character even before it has a prediction.
    mutating func append(_ points: [CGPoint], recognize: (PadDrawing) -> Value?) -> Bool {
        guard Self.isInBounds(points), Self.isLongEnough(points),
              let candidate = path.mutableCopy() else { return false }
        let stroke = Self.path(for: points)
        candidate.addPath(stroke)
        path = candidate
        strokes.append(points)
        prediction = recognize(self)
        return true
    }

    static func isInBounds(_ points: [CGPoint]) -> Bool {
        points.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) }
    }

    // Apply the same tap filter to drag gestures and prerecorded strokes.
    static func isLongEnough(_ points: [CGPoint]) -> Bool {
        guard let first = points.first else { return false }
        var bounds = CGRect(origin: first, size: .zero)
        for point in points.dropFirst() {
            bounds = bounds.union(CGRect(origin: point, size: .zero))
            if max(bounds.width, bounds.height) >= 0.035 { return true }
        }
        return false
    }

    static func path(for points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        if points.count > 1 { path.addLines(between: points) }
        return path
    }
}

extension PadDrawing where Value == Int {
    static func recognizeDigit(_ ink: PadDrawing) -> Int? {
        StrokeRasterizer.rasterize(ink.path).map(NeoMNIST.predict)
    }
}

enum StrokeRasterizer {
    /// Fit the ink into a 20-pixel box, then center its mass as in MNIST.
    static func rasterize(_ path: CGPath) -> [UInt8]? {
        let bounds = path.boundingBoxOfPath
        let scale = 17 / max(bounds.width, bounds.height)
        guard scale.isFinite, scale > 0 else { return nil }
        let side = 28
        var pixels = [UInt8](repeating: 0, count: side * side)
        let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }

            // Convert the top-left origin of a SwiftUI gesture to Quartz coordinates.
            context.translateBy(x: 14, y: 14)
            context.scaleBy(x: scale, y: -scale)
            context.translateBy(x: -bounds.midX, y: -bounds.midY)
            context.setStrokeColor(gray: 1, alpha: 1)
            context.setLineWidth(3 / scale)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.addPath(path)
            context.strokePath()
            return true
        }
        guard rendered else { return nil }

        var mass = 0, xMoment = 0, yMoment = 0
        for (i, pixel) in pixels.enumerated() where pixel != 0 {
            mass += Int(pixel)
            xMoment += Int(pixel) * (i % side)
            yMoment += Int(pixel) * (i / side)
        }
        guard mass > 0 else { return nil }
        let dx = 14 - Int((Double(xMoment) / Double(mass)).rounded())
        let dy = 14 - Int((Double(yMoment) / Double(mass)).rounded())
        var centered = [UInt8](repeating: 0, count: pixels.count)
        for (i, pixel) in pixels.enumerated() where pixel != 0 {
            let x = i % side + dx, y = i / side + dy
            if (0..<side).contains(x), (0..<side).contains(y) {
                centered[y * side + x] = pixel
            }
        }
        return centered
    }
}
