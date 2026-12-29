import DigitPad
import SwiftUI
import XCTest

final class DigitPadLayoutTests: XCTestCase {
    @MainActor
    private func size(
        of view: some View,
        proposed: ProposedViewSize = .unspecified
    ) throws -> CGSize {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = proposed
        var measured: CGSize?
        renderer.render { size, _ in measured = size }
        return try XCTUnwrap(measured)
    }

    @MainActor
    func testIdealSizeKeepsTheDrawingSurfaceUsable() async throws {
        let pad = DigitPad(value: .constant(nil))
        let ideal = CGSize(width: 200, height: 200)
        XCTAssertEqual(try size(of: pad), ideal)
        let fixed = pad.frame(maxWidth: 200).fixedSize()
        XCTAssertEqual(try size(of: fixed, proposed: .init(width: 380, height: 800)), ideal)
        let card = try size(of: pad.digitPadStyle(.card).fixedSize())
        XCTAssertEqual(card.width, ideal.width)
        XCTAssertGreaterThan(card.height, ideal.height)
    }

    @MainActor
    func testSingleDimensionDeterminesBothSides() async throws {
        let pad = DigitPad(value: .constant(nil))
        for side: CGFloat in [120, 300] {
            let square = CGSize(width: side, height: side)
            XCTAssertEqual(try size(of: pad.frame(width: side)), square)
            XCTAssertEqual(try size(of: pad.frame(height: side)), square)
        }
    }

    @MainActor
    func testPadFitsTheShorterSideOfAConstrainedParent() async throws {
        let pad = DigitPad(value: .constant(nil))
        for proposal in [CGSize(width: 145, height: 210), CGSize(width: 380, height: 150)] {
            let side = min(proposal.width, proposal.height)
            XCTAssertEqual(try size(of: pad, proposed: .init(proposal)), CGSize(width: side, height: side))
        }
    }
}
