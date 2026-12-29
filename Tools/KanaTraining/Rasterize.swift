import Foundation

/// Prepare the same normalized ink for the Python capacity experiments.
@main
struct Rasterize {
    static func main() throws {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        let samples = try JSONDecoder().decode([[[CGPoint]]].self, from: input)
        var images = Data()
        for strokes in samples {
            var ink = PadDrawing<Character>()
            for stroke in strokes {
                _ = ink.append(stroke) { _ in nil }
            }
            guard !ink.path.isEmpty, let pixels = StrokeRasterizer.rasterize(ink.path) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            images.append(contentsOf: pixels)
        }
        FileHandle.standardOutput.write(images)
    }
}
