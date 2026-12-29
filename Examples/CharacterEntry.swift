import DigitPad
import DigitPadKana
import SwiftUI

/// Add both products to the app target to use the optional kana recognizers.
struct CharacterEntry: View {
    enum Script: String, CaseIterable {
        case hiragana = "Hiragana"
        case katakana = "Katakana"

        var recognizer: HandwritingRecognizer {
            switch self {
            case .hiragana: .hiragana
            case .katakana: .katakana
            }
        }
    }

    @State private var script = Script.hiragana
    @State private var character: Character?
    @State private var text = ""

    var body: some View {
        VStack {
            Picker("Writing system", selection: $script) {
                ForEach(Script.allCases, id: \.self) { Text($0.rawValue) }
            }

            Text(text)
            HandwritingPad(value: $character, recognizer: script.recognizer)
                .digitPadStyle(.card)
                .tint(.indigo)
                .frame(maxWidth: 240)

            Button("Add character") {
                guard let character else { return }
                text.append(character)
                self.character = nil
            }
            .disabled(character == nil)
        }
        .padding()
    }
}

#Preview {
    CharacterEntry()
}
