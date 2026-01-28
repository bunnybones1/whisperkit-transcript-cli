import Foundation
import WhisperKit

@main
struct WhisperKitTranscriptCLI {
  static func main() async {
    var audioPath: String?
    var model: String?
    var modelPrefix = "openai"
    var outputPath: String?

    let args = Array(CommandLine.arguments.dropFirst())
    var index = 0
    while index < args.count {
      let arg = args[index]
      switch arg {
      case "-h", "--help":
        printUsage()
        return
      case "--model":
        guard index + 1 < args.count else {
          fputs("error: --model requires a value\n", stderr)
          printUsage()
          exit(64)
        }
        model = args[index + 1]
        index += 1
      case "--model-prefix":
        guard index + 1 < args.count else {
          fputs("error: --model-prefix requires a value\n", stderr)
          printUsage()
          exit(64)
        }
        modelPrefix = args[index + 1]
        index += 1
      case "-o", "--output":
        guard index + 1 < args.count else {
          fputs("error: --output requires a file path\n", stderr)
          printUsage()
          exit(64)
        }
        outputPath = args[index + 1]
        index += 1
      case "--":
        if index + 1 < args.count {
          audioPath = args[index + 1]
        }
        index = args.count
        continue
      default:
        if audioPath == nil {
          audioPath = arg
        }
      }
      index += 1
    }

    guard let audioPath else {
      fputs("error: missing audio file path\n", stderr)
      printUsage()
      exit(64)
    }

    guard FileManager.default.fileExists(atPath: audioPath) else {
      fputs("error: file not found: \(audioPath)\n", stderr)
      exit(66)
    }

    let spinner = outputPath == nil ? nil : ProgressSpinner()
    spinner?.update(state: "Initializing")
    spinner?.start()

    do {
      let defaultModelName = "large-v3"
      let selectedModel = model ?? defaultModelName
      let resolvedModel = resolveModelPattern(model: selectedModel, prefix: modelPrefix)

      if let spinner {
        spinner.update(state: "Checking model \(selectedModel)")
      }

      let config = WhisperKitConfig(model: resolvedModel, load: false)
      let whisperKit = try await WhisperKit(config)

      if let spinner {
        whisperKit.modelStateCallback = { _, state in
          spinner.update(state: state.description)
        }
        whisperKit.transcriptionStateCallback = { state in
          spinner.update(state: state.description)
        }
        spinner.update(state: "Loading models")
      }

      try await whisperKit.loadModels()

      let results = try await whisperKit.transcribe(audioPath: audioPath)
      guard !results.isEmpty else {
        if let spinner {
          await spinner.stop(finalMessage: "Failed")
        }
        fputs("error: no transcription produced\n", stderr)
        exit(1)
      }

      let merged = TranscriptionUtilities.mergeTranscriptionResults(results.map { Optional($0) })
      let text = merged.text.trimmingCharacters(in: .whitespacesAndNewlines)
      if text.isEmpty {
        if let spinner {
          await spinner.stop(finalMessage: "Failed")
        }
        fputs("error: no transcription produced\n", stderr)
        exit(1)
      }

      if let outputPath {
        if let spinner {
          spinner.update(state: "Writing output")
        }
        try text.write(toFile: outputPath, atomically: true, encoding: .utf8)
        if let spinner {
          await spinner.stop(finalMessage: "Finished")
        }
      } else {
        print(text)
      }
    } catch {
      if let spinner {
        await spinner.stop(finalMessage: "Failed")
      }
      fputs("error: \(error)\n", stderr)
      exit(1)
    }
  }

  private static func printUsage() {
    let usage = """
    Usage:
      whisperkit-transcript-cli <audio-path> [-o <output-path>] [--model <model-name>] [--model-prefix <prefix>]

    Quick start:
      whisperkit-transcript-cli ~/Downloads/example.mp3 -o ~/Downloads/example.txt

    Tip:
      Drag a file into Terminal to insert its path.

    Defaults:
      --model large-v3
      --model-prefix openai

    Examples:
      whisperkit-transcript-cli ./audio.m4a
      whisperkit-transcript-cli ./audio.m4a --model large-v3
      whisperkit-transcript-cli ./audio.m4a --model large-v3 --model-prefix openai
      whisperkit-transcript-cli ./audio.m4a --model large-v3 --model-prefix distil
      whisperkit-transcript-cli ./audio.m4a -o ./transcript.txt
    """
    print(usage)
  }

  private static func resolveModelPattern(model: String, prefix: String) -> String {
    let lowered = model.lowercased()
    if model.contains("*") || model.contains("/") {
      return model
    }
    if lowered.contains("openai") || lowered.contains("distil") || lowered.contains("whisper") {
      return model
    }
    if prefix.isEmpty {
      return model
    }
    return "\(prefix)*\(model)"
  }
}

final class ProgressSpinner {
  private let frames = ["-", "\\", "|", "/"]
  private let lock = NSLock()
  private var state = "Working"
  private var lastPrintedCount = 0
  private var frameIndex = 0
  private var task: Task<Void, Never>?

  func start() {
    guard task == nil else { return }
    task = Task {
      while !Task.isCancelled {
        let currentState = lockedState()
        let frame = frames[frameIndex]
        frameIndex = (frameIndex + 1) % frames.count
        writeLine("\(currentState) \(frame)")
        try? await Task.sleep(nanoseconds: 200_000_000)
      }
    }
  }

  func update(state: String) {
    lock.lock()
    self.state = state
    lock.unlock()
  }

  func stop(finalMessage: String) async {
    task?.cancel()
    task = nil
    writeLine(finalMessage, newline: true)
  }

  private func lockedState() -> String {
    lock.lock()
    let current = state
    lock.unlock()
    return current
  }

  private func writeLine(_ line: String, newline: Bool = false) {
    lock.lock()
    let pad = max(0, lastPrintedCount - line.count)
    lastPrintedCount = line.count
    lock.unlock()

    let output = "\r" + line + String(repeating: " ", count: pad) + (newline ? "\n" : "")
    if let data = output.data(using: .utf8) {
      try? FileHandle.standardError.write(contentsOf: data)
    }
  }
}
