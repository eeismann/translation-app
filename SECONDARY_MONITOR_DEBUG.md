# Secondary Monitor Debug Workflow

This project now includes a built-in capture debugger focused on multi-monitor issues.

## In-App Debugger

1. Open the app.
2. Click `Settings`.
3. In `Capture Debugger`:
   - Set `Image capture mode` to `On Screen (Hide Overlay) - Recommended`.
   - Select a coordinate strategy.
   - Click `Run debug capture` while the overlay is on your secondary monitor.
   - Click `Open debug folder` to inspect artifacts.

Artifacts are written under the app's macOS temporary directory:

`$TMPDIR/TranslationAppDebug/<timestamp>/`

Example:

`/var/folders/.../T/TranslationAppDebug/<timestamp>/`

Each run contains:

- `capture.png` - the exact image captured under the overlay.
- `capture-debug.json` - screen geometry + window bounds + chosen strategy.

## Fast Iteration Loop

1. Move overlay to secondary monitor.
2. Run `Run debug capture`.
3. Inspect `capture.png`.
4. If capture is wrong, switch strategy and repeat.
5. Use `Copy debug report` and share the output for deeper fixes.

## Provider + End-to-End Harness

In `Settings > Translation Harness`:

1. Click `Run provider smoke test` to verify API key/model/provider are valid.
2. Click `Run end-to-end harness` while the overlay sits over Figma text.
3. Inspect:
   - `Provider Error Detail` for full HTTP 400+ diagnostics.
   - `Diagnostics Log` for OCR/translation pipeline events.
   - `harness-report.json` in the same artifact folder.

Harness pass criteria:

- OCR detects text (`ocrCount > 0`)
- At least one translated string differs from the original (`changedCount > 0`)

## Terminal Validation

Run build + geometry tests:

```bash
swift build
swift test
```

The geometry tests cover common monitor topologies (right/above layouts and fallback behavior).
