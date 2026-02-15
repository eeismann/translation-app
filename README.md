# TranslationApp

TranslationApp is a macOS floating overlay that translates text directly inside any app window (including Figma) using OCR plus an LLM provider.

## Features

- Floating translation zone with live in-place overlays.
- OCR with Apple Vision and an enhanced fallback pass.
- Translation providers: OpenAI and Anthropic.
- Configurable languages: source can be `auto` or explicit language code.
- Configurable languages: target can be quick-pick or custom API-supported ISO/BCP-47 code.
- Multi-monitor capture modes and coordinate strategies.
- Built-in diagnostics: provider smoke test and end-to-end capture + OCR + translation harness.
- Debug artifact export (`capture.png`, `capture-debug.json`, `harness-report.json`).

## Pipeline

1. Position the overlay over source text.
2. Capture pixels underneath the overlay.
3. Run OCR to detect text segments and bounding boxes.
4. Translate segments via selected provider/model.
5. Draw translated text back at the original coordinates.

## Requirements

- macOS 13+
- Screen Recording permission (System Settings -> Privacy and Security -> Screen Recording).
- API key with active billing/credits for at least one provider.
- OpenAI: API key + API quota.
- Anthropic: API key + API credits.

## Build and run

```bash
swift build
swift run TranslationApp
```

Run tests:

```bash
swift test
```

Bundle app:

```bash
./bundle_app.sh
```

## Setup

1. Open Settings (`Cmd+,`) or click the header gear button.
2. Choose provider (`OpenAI` or `Anthropic`).
3. Enter API key.
4. Set model (or click `Use recommended model`).
5. Set source language (`auto` recommended for mixed content).
6. Set target language code.
7. Run `Run provider smoke test` before first live capture.

## Language configuration

The app supports broad language coverage through provider model support:

- Source language can be `auto` (model detects per segment) or a manual code like `pt`, `ja`, `de`.
- Target language can be any provider-supported code, including regional variants like `fr-CA`, `pt-BR`, `zh-TW`.
- Quick-pick entries are convenience values only; custom codes are fully supported.

## Capture and monitor debugging

Use Settings -> `Capture Debugger`:

- `Image capture mode`: `On Screen (Hide Overlay) - Recommended` or `Below Window (Legacy)`.
- `Coordinate strategy`: `Use CGWindow Bounds (Recommended)`, `Use Primary Display Height`, or `Use Desktop Union Height`.

Debug actions:

- `Run debug capture`
- `Copy debug report`
- `Open debug folder`

Artifacts are written to:

`$TMPDIR/TranslationAppDebug/<timestamp>/`

## Translation harness

Use Settings -> `Translation Harness`:

- `Run provider smoke test` validates API/provider/model.
- `Run end-to-end harness` validates capture + OCR + translation.
- `Provider Error Detail` shows parsed HTTP/provider errors.
- `Diagnostics Log` shows pipeline events and counters.

Harness pass condition:

- `ocrCount > 0`
- `changedCount > 0`

## Troubleshooting

### Provider error: quota/credits

- OpenAI `insufficient_quota` means your API account has no available quota.
- Anthropic low-credit errors mean API credits are exhausted.
- Chat subscriptions and API billing are separate for both providers.

### Capture shows wallpaper or wrong window

1. Set `Image capture mode` to `On Screen (Hide Overlay) - Recommended`.
2. Run `Run debug capture`.
3. Check `capture.png` in the debug folder.
4. If needed, switch coordinate strategy and retry.

### OCR returns zero segments

1. Confirm `capture.png` contains real UI text (not wallpaper/background).
2. Enlarge the overlay to include more text.
3. Keep text fully inside the capture zone.
4. Run end-to-end harness and inspect diagnostics.

## API and billing notes

- `Get API key` in Settings opens the provider key page.
- OpenAI API usage is billed separately from ChatGPT Plus/Pro.
- Anthropic API usage is billed separately from Claude chat plans.
- API calls can incur usage-based charges on both providers.

## Security note

API keys are currently stored in `UserDefaults`. For broader distribution, migrate key storage to macOS Keychain.

## Repository layout

- `Sources/TranslationApp` - app source
- `Tests/TranslationAppTests` - geometry and service tests
- `SECONDARY_MONITOR_DEBUG.md` - focused monitor debug workflow
