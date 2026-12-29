import Darwin
import Foundation

/// Run once per process to measure a fresh classifier and shared spatial table.
/// Build from the repository root with `swiftc -O -package-name DigitPad
/// Sources/DigitPad/NeoMNIST.swift Tools/KanaTraining/Benchmark.swift -o benchmark`.
@main
struct Benchmark {
    private struct Clock {
        let wall = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let cpu = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
    }

    /// The entire process's physical footprint, including system library allocations.
    private static func footprint() -> UInt64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info.phys_footprint : nil
    }

    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 2 || args.count == 3,
              let labels = ["hiragana": 72, "katakana": 73, "digits": 10][args[1]],
              args[1] != "digits" || args.count == 3 else {
            print("Usage: benchmark {hiragana|katakana} [validation-directory] or benchmark digits <mnist-directory>")
            exit(2)
        }
        let script = args[1]
        let folder = URL(fileURLWithPath: args.count == 3 ? args[2] : ".build/kana-training")
        let digits = script == "digits"
        let seeds = digits ? [] : Array(try Data(contentsOf: URL(
            fileURLWithPath: "Sources/DigitPadKana/Resources/\(script).bin"
        )))
        let imageFile = digits ? "t10k-images-idx3-ubyte" : "\(script).images"
        let referenceFile = digits ? "numpy_pred.bin" : "\(script).predictions"
        let images = try Data(contentsOf: folder.appendingPathComponent(imageFile))
        let expected = Array(try Data(contentsOf: folder.appendingPathComponent(referenceFile)))
        let header = digits ? 16 : 0
        precondition(!expected.isEmpty && images.count == header + 784 * expected.count)
        let samples = expected.indices.map { index in
            let start = header + index * 784
            return Array(images[start..<(start + 784)])
        }

        // Exclude I/O, input conversion and measurement setup. Digit initialization
        // occurs inside the first prediction because the digit classifier is lazy.
        _ = Clock()
        _ = footprint()
        let before = footprint()
        let start = Clock()
        let model = digits ? nil : NeoClassifier(labels: labels, seeds: seeds)
        let predict = model?.predict ?? NeoMNIST.predict
        let ready = Clock()
        let initialized = footprint()
        let firstStart = Clock()
        let first = predict(samples[0])
        let firstEnd = Clock()
        let firstFootprint = footprint()
        precondition(first == Int(expected[0]))

        // Verify a full pass before timing the steady state.
        for i in samples.indices {
            precondition(predict(samples[i]) == Int(expected[i]), "Unexpected prediction at image \(i)")
        }
        let passes = 10
        var checksum = 0
        let warmStart = Clock()
        for _ in 0..<passes {
            for pixels in samples {
                checksum += predict(pixels)
            }
        }
        let warmEnd = Clock()
        let after = footprint()
        precondition(checksum == passes * expected.reduce(0) { $0 + Int($1) })

        func timing(_ name: String, _ wall: UInt64, _ cpu: UInt64, count: Int = 1) {
            let divisor = Double(count) * 1_000
            print("\(name)_wall_us=\(Double(wall) / divisor) \(name)_cpu_us=\(Double(cpu) / divisor)")
        }
        print("model=\(script) samples=\(samples.count) passes=\(passes) checksum=\(checksum)")
        if !digits {
            timing("init", ready.wall - start.wall, ready.cpu - start.cpu)
        }
        timing("cold", (ready.wall - start.wall) + (firstEnd.wall - firstStart.wall),
               (ready.cpu - start.cpu) + (firstEnd.cpu - firstStart.cpu))
        timing("warm", warmEnd.wall - warmStart.wall, warmEnd.cpu - warmStart.cpu, count: passes * samples.count)
        let bytes = MemoryLayout<Double>.stride
        print("shared_bytes=\(784 * 20 * bytes) coefficients_bytes=\(120 * labels * bytes)")
        if let before, let initialized, let firstFootprint, let after {
            print("before_bytes=\(before) initialized_bytes=\(initialized) cold_bytes=\(firstFootprint) warm_bytes=\(after)")
        }
    }
}
