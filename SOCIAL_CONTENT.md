# Social Content Pack

## LinkedIn Article

**Suggested title:** Building a macOS Translation Overlay That Works Across Monitors, Providers, and Languages

I built a desktop app called **TranslationApp** for a simple workflow problem: translating UI text directly where it appears, without copy/paste loops.

The app is a floating overlay that sits above tools like Figma, web apps, and desktop software. When I click Translate, it captures pixels under the overlay, runs OCR with Apple Vision, sends text segments to a translation model (OpenAI or Anthropic), and draws translated text back in place.

### What I shipped

- Floating translation zone with in-place text replacement
- OCR with an enhanced fallback pass for hard captures
- Provider support for OpenAI and Anthropic
- Configurable source and target languages
- Source can be auto-detect or explicit code
- Target can be quick-pick or custom ISO/BCP-47 code
- Built-in smoke test and end-to-end harness

### Biggest engineering challenge: capture reliability

The hardest issue was not the model. It was multi-monitor screen capture.

If coordinate conversion is even slightly wrong, the app can capture wallpaper or background instead of the target window. OCR then returns zero segments, and the translation pipeline looks broken even though the API is fine.

To solve this, I added:

- Multiple coordinate strategies for different monitor layouts
- A recommended capture mode that hides the overlay, captures on-screen pixels, then restores it
- Per-run debug artifacts (`capture.png`, `capture-debug.json`, `harness-report.json`)
- Structured diagnostics with capture/OCR/translation counts

### Why the harness changed everything

The harness turned vague bug reports into deterministic failures:

- Did capture return the right pixels?
- Did OCR detect any segments?
- Did translations change source text?
- Did provider auth/quota fail?

It now gives a clear pass/fail summary plus a report file for each run.

### Practical billing lesson

I repeatedly hit provider errors that looked like app bugs:

- OpenAI: `insufficient_quota`
- Anthropic: low credit / billing errors

In both ecosystems, chat subscriptions and API billing are separate. Adding full provider error details in-app removed a lot of debugging noise.

### What is next

- Move API key storage from UserDefaults to Keychain
- Expand OCR preprocessing profiles
- Improve style-aware text rendering for translated overlays

If you are building OCR + LLM UI tooling, I am happy to compare notes on architecture and debugging patterns.

---

## X / Twitter Thread

1. I built a macOS app that translates UI text in place over any app window (including Figma), no copy/paste loop.

2. Pipeline: overlay -> screen capture -> OCR (Apple Vision) -> translate (OpenAI/Anthropic) -> render translated text at same coordinates.

3. Hardest bug: multi-monitor capture.  
Correct-looking math can still capture wallpaper instead of the target app.

4. I added a recommended capture mode that hides the overlay, captures composed on-screen pixels, then restores the overlay.

5. I also added coordinate strategy switching to handle mixed monitor layouts and WindowServer/AppKit coordinate differences.

6. To debug faster, each run can emit:
- `capture.png`
- `capture-debug.json`
- `harness-report.json`

7. End-to-end harness now reports:
- OCR count
- translated count
- changed translation count
- pass/fail summary

8. Many failures were billing, not code:
- OpenAI `insufficient_quota`
- Anthropic low credits

9. Important: chat subscriptions and API billing are separate for both providers.

10. Language support is now configurable across API-supported languages:
- source `auto` or manual code
- target quick-pick or any ISO/BCP-47 code

11. Main takeaway: for OCR + LLM products, observability is a product feature, not a nice-to-have.

12. If useful, I can share implementation patterns for robust capture geometry, OCR fallback, and provider-agnostic translation layers.

---

## Optional Single-Post Version (X / LinkedIn Short)

Built a macOS app that translates UI text directly in place over any window.  
Stack: screen capture + Apple Vision OCR + OpenAI/Anthropic translation + overlay rendering.

The hard part was multi-monitor reliability. I added capture modes, coordinate strategies, and a harness that outputs `capture.png`, `capture-debug.json`, and `harness-report.json` so failures are diagnosable instead of guesswork.

Also added language configuration across API-supported codes (`auto` source + custom target codes).  
Big lesson: API billing/quota errors can look like app bugs unless provider diagnostics are first-class.
