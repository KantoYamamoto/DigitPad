/// A fixed-width base-95 number. Space is zero, "~" is 94.
enum Seed {
    static let characters = 47
    static let byteCount = 39

    static func pack(_ seed: [UInt8]) -> [UInt8] {
        precondition(seed.count == characters)
        precondition(seed.allSatisfy { (32...126).contains($0) })
        var bytes = [UInt8](repeating: 0, count: byteCount)
        for character in seed {
            // Multiply the big-endian integer by 95 and add the next digit.
            var carry = Int(character) - 32
            for i in bytes.indices.reversed() {
                let value = Int(bytes[i]) * 95 + carry
                bytes[i] = UInt8(value % 256)
                carry = value / 256
            }
            precondition(carry == 0)
        }
        return bytes
    }

    static func unpack(_ bytes: [UInt8]) -> [UInt8] {
        precondition(bytes.count == byteCount)
        var quotient = bytes
        var seed = [UInt8](repeating: 0, count: characters)
        // Decode all 47 digits even after reaching zero to restore leading spaces.
        for i in seed.indices.reversed() {
            var remainder = 0
            for j in quotient.indices {
                let value = remainder * 256 + Int(quotient[j])
                quotient[j] = UInt8(value / 95)
                remainder = value % 95
            }
            seed[i] = UInt8(remainder + 32)
        }
        precondition(quotient.allSatisfy { $0 == 0 }, "Value exceeds 47 base-95 digits")
        return seed
    }
}
