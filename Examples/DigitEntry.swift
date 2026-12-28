import DigitPad
import SwiftUI

/// Copy this view into an app target that links the DigitPad product.
struct DigitEntry: View {
    @State private var digit: Int?
    @State private var digits = ""

    var body: some View {
        VStack(spacing: 16) {
            Text(digits.isEmpty ? "Enter a number" : digits)
                .font(.title2.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            DigitPad(value: $digit)
                .digitPadStyle(.card)
                .tint(.indigo)
                .foregroundStyle(.purple)
                .digitPadLineWidth(8)
                .frame(maxWidth: 240)
            HStack {
                Button("Delete") {
                    if !digits.isEmpty { digits.removeLast() }
                }
                .disabled(digits.isEmpty)

                Button("Add digit") {
                    guard let digit else { return }
                    digits.append(String(digit))
                    self.digit = nil
                }
                .buttonStyle(.borderedProminent)
                .disabled(digit == nil)
            }
        }
        .padding()
    }
}

#Preview {
    DigitEntry()
}
