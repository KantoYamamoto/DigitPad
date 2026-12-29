import XCTest

@testable import DigitPad

final class NeoMNISTTests: XCTestCase {
    func testPackedSeedRestoresTheOriginalClassifierBytes() {
        let original = "+0GZe1hI-YUmra./_J&UyWxx=xq3f+2_e|#p&fw&0 &SsG-R.b%]Ho@9P"
        XCTAssertEqual(NeoMNIST.packedSeed.count, 47)
        XCTAssertEqual(NeoMNIST.unpackSeed(), Array(original.utf8))
    }
}
