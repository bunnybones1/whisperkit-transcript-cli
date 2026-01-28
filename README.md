# whisperkit-transcript-cli

A friendly, local, command‑line transcription tool for macOS using WhisperKit and Apple Silicon.

It runs entirely on your machine (Core ML + Neural Engine when available), so your audio stays local.

## Quick start (copy/paste)
```bash
swift build -c release
./.build/release/whisperkit-transcript-cli \
  ~/Downloads/example.mp3 \
  -o ~/Downloads/example.txt
```

## Requirements
- macOS 14+
- Xcode 15+ (Swift 5.9+)

## Build
```bash
swift build -c release
```

## Basic usage
Transcribe and print to the terminal:
```bash
./.build/release/whisperkit-transcript-cli <audio-path>
```

Transcribe and write to a file (shows progress):
```bash
./.build/release/whisperkit-transcript-cli <audio-path> -o <output-path>
```

Tip: You can drag a file into Terminal to insert its path.

## Models (simple)
- Default: `large-v3` (highest quality, slower)
- Choose a model with `--model`
- Choose a model family with `--model-prefix` (defaults to `openai`)

### Common model names
These are the typical Whisper variants supported by WhisperKit:
- `tiny`, `tiny.en`
- `base`, `base.en`
- `small`, `small.en`
- `medium`, `medium.en`
- `large`, `large-v2`, `large-v3`

If you pass `--model-prefix distil`, WhisperKit will try the distil versions of the same variants when available. If a model isn’t available, you’ll get a clear “models unavailable” error—then try a different size or prefix.

Examples:
```bash
# Highest quality (default)
./.build/release/whisperkit-transcript-cli <audio-path>

# Explicit model choice
./.build/release/whisperkit-transcript-cli <audio-path> --model large-v3

# Distil models (faster, lower quality)
./.build/release/whisperkit-transcript-cli <audio-path> --model large-v3 --model-prefix distil
```

## Progress and responsiveness
- When you use `-o`, the CLI shows live status on stderr (model download/load + transcription state).
- During transcription it shows percentage and time (e.g. `Transcribing 42% (07:12/17:05)`).
- First run may take a while because models are downloaded locally.

## Troubleshooting
- **“Models are unavailable”**
  - Check your network on the first run (models download once).
  - Try an explicit model name: `--model large-v3`.
  - Try a different prefix: `--model-prefix openai` or `--model-prefix distil`.
- **“file not found”**
  - Use an absolute path or drag the file into Terminal to insert the path.

## Notes
- WhisperKit uses Core ML and will use the Apple Neural Engine when available for the chosen model.
- Any audio format supported by AVFoundation should work (e.g. mp3, m4a, wav).
