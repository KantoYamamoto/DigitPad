import CoreGraphics

/// Each stroke is a separate polyline in the unit square, with the origin at the top left.
struct DigitDrawing {
    private(set) var path: CGPath = CGMutablePath()
    private(set) var prediction: Int?

    /// Returns the new prediction, or nil if the gesture was ignored.
    @discardableResult
    mutating func append(_ points: [CGPoint]) -> Int? {
        guard points.count > 1 else { return nil }
        let stroke = Self.path(for: points)
        let bounds = stroke.boundingBoxOfPath
        // A tap or a slight tremor should neither predict zero nor disturb a previous digit.
        guard !bounds.isNull, max(bounds.width, bounds.height) >= 0.035 else { return nil }

        // Never mutate an accepted path while evaluating a tentative stroke.
        guard let candidate = path.mutableCopy() else { return nil }
        candidate.addPath(stroke)
        guard let pixels = Self.rasterize(candidate) else { return nil }
        path = candidate
        prediction = NeoMNIST.predict(pixels)
        return prediction
    }

    static func path(for points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        if points.count > 1 { path.addLines(between: points) }
        return path
    }

    /// Fit the ink into a 20-pixel box, then center its mass as in MNIST.
    private static func rasterize(_ path: CGPath) -> [UInt8]? {
        let bounds = path.boundingBoxOfPath
        let scale = 17 / max(bounds.width, bounds.height)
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
