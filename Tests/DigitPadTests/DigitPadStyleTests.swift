#if os(macOS)
import AppKit
import SwiftUI
import XCTest

@testable import DigitPad

final class DigitPadStyleTests: XCTestCase {
    func testAccessibilityStringsAreBundledInBothLanguages() throws {
        let labels = ["Digit", "Empty", "Clear", "Character"]
        for (language, expected) in [("en", labels), ("ja", ["数字入力", "未入力", "消去", "文字入力"])] {
            let url = try XCTUnwrap(Bundle.module.url(forResource: language, withExtension: "lproj"))
            let bundle = try XCTUnwrap(Bundle(url: url))
            XCTAssertEqual(labels.map { bundle.localizedString(forKey: $0, value: "missing", table: nil) }, expected)
        }
    }

    @MainActor
    private func render(_ content: some View) throws -> CGImage {
        // A fully transparent view can skip drawing. Give each render a cleared bitmap.
        var image: CGImage?
        ImageRenderer(content: content.frame(width: 160)).render { size, draw in
            guard let context = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height),
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.clear(CGRect(origin: .zero, size: size))
            draw(context)
            image = context.makeImage()
        }
        return try XCTUnwrap(image)
    }

    private func alphaValues(in image: CGImage) -> [CGFloat] {
        let bitmap = NSBitmapImageRep(cgImage: image)
        return (0..<image.height).flatMap { y in
            (0..<image.width).map { x in bitmap.colorAt(x: x, y: y)!.alphaComponent }
        }
    }

    @MainActor
    func testDefaultSurfaceIsSquareAndTransparent() async throws {
        let image = try render(DigitPad(value: .constant(nil)))
        XCTAssertEqual(image.width, image.height)
        let pixels = alphaValues(in: image)
        XCTAssertTrue(pixels.allSatisfy { $0 == 0 })
    }

    @MainActor
    func testGuidesDoNotAddControlsOrBackground() async throws {
        let image = try render(DigitPad(value: .constant(nil), showsGuides: true))
        XCTAssertEqual(image.width, image.height)
        let alpha = alphaValues(in: image)
        XCTAssertTrue(alpha.contains { $0 > 0 })
        XCTAssertEqual(alpha[image.width * 10 + 10], 0)
    }

    @MainActor
    func testCardAndControlOverrides() async throws {
        let card = try render(DigitPad(value: .constant(7)).digitPadStyle(.card))
        XCTAssertGreaterThan(card.height, card.width)
        let compact = try render(
            DigitPad(value: .constant(nil), showsGuides: false, showsControls: false)
                .digitPadStyle(.card)
        )
        XCTAssertEqual(compact.width, compact.height)
        XCTAssertGreaterThan(alphaValues(in: compact)[compact.width * 10 + 10], 0)

        let controls = try render(DigitPad(value: .constant(7), showsControls: true))
        XCTAssertGreaterThan(controls.height, controls.width)
    }
}
#endif
