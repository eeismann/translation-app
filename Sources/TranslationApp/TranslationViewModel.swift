import SwiftUI
import Vision
import CoreGraphics
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

final class TranslationViewModel: ObservableObject {
    @Published var textOverlays: [TextOverlay] = []
    @Published var isTranslating: Bool = false
    @Published var capturedImage: NSImage? = nil
    @Published var statusMessage: String = "Ready"

    @Published var selectedProvider: TranslationProvider {
        didSet {
            if oldValue != selectedProvider && (model.isEmpty || model == oldValue.defaultModel) {
                model = selectedProvider.defaultModel
            }
            defaults.set(selectedProvider.rawValue, forKey: DefaultsKey.provider)
        }
    }

    @Published var apiKey: String {
        didSet {
            defaults.set(apiKey, forKey: DefaultsKey.apiKey)
        }
    }

    @Published var model: String {
        didSet {
            defaults.set(model, forKey: DefaultsKey.model)
        }
    }

    @Published var sourceLanguageCode: String {
        didSet {
            defaults.set(sourceLanguageCode, forKey: DefaultsKey.sourceLanguageCode)
        }
    }

    @Published var targetLanguageCode: String {
        didSet {
            defaults.set(targetLanguageCode, forKey: DefaultsKey.targetLanguageCode)
        }
    }

    @Published var isSettingsPresented: Bool = false

    @Published var isDebugCaptureEnabled: Bool {
        didSet {
            defaults.set(isDebugCaptureEnabled, forKey: DefaultsKey.debugCaptureEnabled)
        }
    }

    @Published var captureCoordinateStrategy: CaptureCoordinateStrategy {
        didSet {
            defaults.set(captureCoordinateStrategy.rawValue, forKey: DefaultsKey.captureCoordinateStrategy)
        }
    }

    @Published var captureImageMode: CaptureImageMode {
        didSet {
            defaults.set(captureImageMode.rawValue, forKey: DefaultsKey.captureImageMode)
        }
    }

    @Published var lastCaptureDebugInfo: CaptureDebugInfo?
    @Published var lastProviderErrorMessage: String = ""
    @Published var diagnosticsLogText: String = ""
    @Published var lastHarnessSummary: String = "Harness not run yet."
    @Published var lastHarnessReportPath: String?

    private let translationService: TranslationService
    private let defaults = UserDefaults.standard
    private var captureTask: Task<Void, Never>?
    private var debounceTask: Task<Void, Never>?
    private var activeCaptureToken = UUID()
    private var diagnosticsLines: [String] = []
    private let ciContext = CIContext(options: nil)

    // Direct reference to the window we are controlling/capturing under
    weak var targetWindow: NSWindow?

    private var isAutoTranslationActive = false

    private enum DefaultsKey {
        static let provider = "translation.provider"
        static let apiKey = "translation.apiKey"
        static let model = "translation.model"
        static let sourceLanguageCode = "translation.sourceLanguageCode"
        static let targetLanguageCode = "translation.targetLanguageCode"
        static let debugCaptureEnabled = "debug.captureEnabled"
        static let captureCoordinateStrategy = "debug.captureCoordinateStrategy"
        static let captureImageMode = "debug.captureImageMode"
    }

    private struct CaptureTarget {
        let windowID: CGWindowID
        let frame: CGRect
    }

    private struct CapturedFrame {
        let image: CGImage
        let debugInfo: CaptureDebugInfo
    }

    private struct HarnessOutcome {
        let statusMessage: String
        let reportPath: String?
    }

    init(translationService: TranslationService = TranslationService()) {
        self.translationService = translationService

        let providerRawValue = defaults.string(forKey: DefaultsKey.provider) ?? ""
        let provider = TranslationProvider(rawValue: providerRawValue) ?? .openAI
        let storedModel = defaults.string(forKey: DefaultsKey.model) ?? provider.defaultModel

        let strategyRawValue = defaults.string(forKey: DefaultsKey.captureCoordinateStrategy) ?? ""
        let strategy = CaptureCoordinateStrategy(rawValue: strategyRawValue) ?? .windowInfoBounds
        let modeRawValue = defaults.string(forKey: DefaultsKey.captureImageMode) ?? ""
        let mode = CaptureImageMode(rawValue: modeRawValue) ?? .onScreenWithOverlayHidden

        _selectedProvider = Published(initialValue: provider)
        _apiKey = Published(initialValue: defaults.string(forKey: DefaultsKey.apiKey) ?? "")
        _model = Published(initialValue: storedModel)
        _sourceLanguageCode = Published(initialValue: defaults.string(forKey: DefaultsKey.sourceLanguageCode) ?? LanguageCatalog.autoDetectCode)
        _targetLanguageCode = Published(initialValue: defaults.string(forKey: DefaultsKey.targetLanguageCode) ?? "en")
        _isDebugCaptureEnabled = Published(initialValue: defaults.bool(forKey: DefaultsKey.debugCaptureEnabled))
        _captureCoordinateStrategy = Published(initialValue: strategy)
        _captureImageMode = Published(initialValue: mode)

        self.translationService.onDiagnosticEvent = { [weak self] message in
            self?.appendDiagnostic("[service] \(message)")
        }
        appendDiagnostic("view model initialized provider=\(provider.rawValue) model=\(storedModel) captureMode=\(mode.rawValue)")
    }

    func captureAndTranslate(windowFrame: CGRect? = nil, windowID: CGWindowID? = nil) {
        runCapturePipeline(
            windowFrame: windowFrame,
            windowID: windowID,
            shouldTranslate: true,
            forceDebugSnapshot: false
        )
    }

    func runDebugCapture(windowFrame: CGRect? = nil, windowID: CGWindowID? = nil) {
        runCapturePipeline(
            windowFrame: windowFrame,
            windowID: windowID,
            shouldTranslate: false,
            forceDebugSnapshot: true
        )
    }

    func runEndToEndHarness(windowFrame: CGRect? = nil, windowID: CGWindowID? = nil) {
        runCapturePipeline(
            windowFrame: windowFrame,
            windowID: windowID,
            shouldTranslate: true,
            forceDebugSnapshot: true,
            isHarnessRun: true
        )
    }

    func runProviderSmokeTest() {
        let configuration = buildTranslationConfiguration()
        guard !configuration.apiKey.isEmpty else {
            statusMessage = "Add an API key in settings."
            isSettingsPresented = true
            return
        }

        captureTask?.cancel()
        isTranslating = true
        statusMessage = "Running provider smoke test..."
        appendDiagnostic("smoke test starting provider=\(configuration.provider.rawValue) model=\(configuration.model)")

        captureTask = Task(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }
            do {
                let inputTexts = [
                    "Pagamento concluido",
                    "Continuar com a assinatura"
                ]
                let translated = try await self.translationService.translateBatch(
                    texts: inputTexts,
                    configuration: configuration
                )
                let mapped = inputTexts.map { "\($0) -> \(translated[$0] ?? "<missing>")" }
                let changedCount = inputTexts.filter { translated[$0] != $0 }.count
                let status = changedCount > 0
                    ? "Smoke test passed (\(changedCount)/\(inputTexts.count) changed)."
                    : "Smoke test returned unchanged text."

                await MainActor.run {
                    self.isTranslating = false
                    self.statusMessage = status
                    self.lastProviderErrorMessage = ""
                    self.appendDiagnostic("smoke test result: \(mapped.joined(separator: " | "))")
                }
            } catch {
                await MainActor.run {
                    self.isTranslating = false
                    self.statusMessage = self.errorStatusMessage(error)
                    self.appendDiagnostic("smoke test failed: \(error.localizedDescription)")
                }
            }
        }
    }

    func onWindowFrameChanged() {
        debounceTask?.cancel()
        guard isAutoTranslationActive else { return }

        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            guard let self = self else { return }
            await MainActor.run {
                self.captureAndTranslate()
            }
        }
    }

    func clearTranslation() {
        captureTask?.cancel()
        debounceTask?.cancel()
        textOverlays = []
        capturedImage = nil
        isAutoTranslationActive = false
        isTranslating = false
        statusMessage = "Cleared."
    }

    func enableTranslation() {
        isAutoTranslationActive = true
        statusMessage = "Auto-translation enabled."
    }

    func openAPIKeyPage() {
        guard let url = selectedProvider.apiKeyURL else { return }
        NSWorkspace.shared.open(url)
    }

    func openDebugArtifactsFolder() {
        let folderURL = debugArtifactsRootURL
        try? FileManager.default.createDirectory(
            at: folderURL,
            withIntermediateDirectories: true
        )
        NSWorkspace.shared.open(folderURL)
    }

    func setSourceLanguageCode(_ code: String) {
        let normalized = normalizeLanguageCode(code, allowAuto: true)
        sourceLanguageCode = normalized.isEmpty ? LanguageCatalog.autoDetectCode : normalized
        appendDiagnostic("source language set to \(sourceLanguageCode)")
    }

    func setTargetLanguageCode(_ code: String) {
        let normalized = normalizeLanguageCode(code, allowAuto: false)
        guard !normalized.isEmpty else { return }
        targetLanguageCode = normalized
        appendDiagnostic("target language set to \(targetLanguageCode)")
    }

    func copyDiagnosticsToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(diagnosticsLogText, forType: .string)
        statusMessage = "Copied diagnostics log."
    }

    func clearDiagnostics() {
        diagnosticsLines.removeAll()
        diagnosticsLogText = ""
        lastProviderErrorMessage = ""
        lastHarnessSummary = "Harness not run yet."
        lastHarnessReportPath = nil
        statusMessage = "Diagnostics cleared."
    }

    func copyDebugReportToClipboard() {
        guard let debugInfo = lastCaptureDebugInfo else {
            statusMessage = "No debug capture has been run yet."
            return
        }

        let report = buildDebugReport(debugInfo: debugInfo)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(report, forType: .string)
        statusMessage = "Copied debug report."
    }

    func copyToClipboard() {
        let sortedText = textOverlays
            .sorted { lhs, rhs in
                if abs(lhs.boundingBox.minY - rhs.boundingBox.minY) > 2 {
                    return lhs.boundingBox.minY < rhs.boundingBox.minY
                }
                return lhs.boundingBox.minX < rhs.boundingBox.minX
            }
            .map(\.translatedText)
            .joined(separator: "\n")

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(sortedText, forType: .string)
        statusMessage = "Copied translation."
    }

    private func runCapturePipeline(
        windowFrame: CGRect?,
        windowID: CGWindowID?,
        shouldTranslate: Bool,
        forceDebugSnapshot: Bool,
        isHarnessRun: Bool = false
    ) {
        if shouldTranslate && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            statusMessage = "Add an API key in settings."
            isSettingsPresented = true
            return
        }

        guard let target = resolveCaptureTarget(windowFrame: windowFrame, windowID: windowID) else {
            statusMessage = "Unable to find target window."
            return
        }

        captureTask?.cancel()
        let captureToken = UUID()
        activeCaptureToken = captureToken
        isTranslating = true
        statusMessage = isHarnessRun
            ? "Running end-to-end harness..."
            : (shouldTranslate ? "Capturing screen..." : "Running debug capture...")
        appendDiagnostic("capture pipeline start strategy=\(captureCoordinateStrategy.rawValue) translate=\(shouldTranslate) harness=\(isHarnessRun)")

        let configuration = buildTranslationConfiguration()
        captureTask = Task(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }

            do {
                let capturedFrame = try await self.captureImage(
                    windowFrame: target.frame,
                    windowID: target.windowID,
                    forceDebugSnapshot: forceDebugSnapshot
                )
                if Task.isCancelled { return }
                self.appendDiagnostic("capture rect \(ScreenCaptureGeometry.rectDescription(capturedFrame.debugInfo.captureRect))")

                let nsImage = NSImage(cgImage: capturedFrame.image, size: target.frame.size)
                let overlays: [TextOverlay]
                let status: String
                var harnessOutcome: HarnessOutcome?

                if shouldTranslate {
                    let ocrHints = self.ocrLanguageHints(configuration: configuration)
                    let recognizedSegments = try self.performOCR(
                        on: capturedFrame.image,
                        frame: target.frame,
                        languageHints: ocrHints
                    )
                    if Task.isCancelled { return }
                    self.appendDiagnostic("OCR segments detected count=\(recognizedSegments.count)")
                    overlays = recognizedSegments.isEmpty
                        ? []
                        : try await self.buildOverlays(
                            from: recognizedSegments,
                            configuration: configuration
                        )
                    self.appendDiagnostic("translated overlays count=\(overlays.count)")

                    if isHarnessRun {
                        harnessOutcome = self.buildHarnessOutcome(
                            recognizedSegments: recognizedSegments,
                            overlays: overlays,
                            debugInfo: capturedFrame.debugInfo,
                            configuration: configuration
                        )
                    }

                    status = harnessOutcome?.statusMessage
                        ?? (overlays.isEmpty
                            ? "No text detected."
                            : "Translated \(overlays.count) segment\(overlays.count == 1 ? "" : "s").")
                } else {
                    overlays = []
                    status = capturedFrame.debugInfo.artifactDirectory == nil
                        ? "Debug capture complete."
                        : "Debug capture complete (artifacts saved)."
                }
                let finalHarnessOutcome = harnessOutcome

                await MainActor.run {
                    guard self.activeCaptureToken == captureToken else { return }
                    self.capturedImage = nsImage
                    self.textOverlays = overlays
                    self.lastCaptureDebugInfo = capturedFrame.debugInfo
                    if let finalHarnessOutcome {
                        self.lastHarnessSummary = finalHarnessOutcome.statusMessage
                        self.lastHarnessReportPath = finalHarnessOutcome.reportPath
                    }
                    self.isTranslating = false
                    self.statusMessage = status
                }
            } catch is CancellationError {
                return
            } catch {
                await MainActor.run {
                    guard self.activeCaptureToken == captureToken else { return }
                    self.isTranslating = false
                    self.statusMessage = self.errorStatusMessage(error)
                    self.appendDiagnostic("capture pipeline failed: \(error.localizedDescription)")
                }
            }
        }
    }

    private func resolveCaptureTarget(
        windowFrame: CGRect?,
        windowID: CGWindowID?
    ) -> CaptureTarget? {
        if let wID = windowID, let frame = windowFrame, frame.width > 0, frame.height > 0 {
            return CaptureTarget(windowID: wID, frame: frame)
        }

        guard let window = targetWindow else { return nil }
        let frame = window.frame
        guard frame.width > 0, frame.height > 0 else { return nil }

        return CaptureTarget(
            windowID: CGWindowID(window.windowNumber),
            frame: frame
        )
    }

    private func captureImage(
        windowFrame: CGRect,
        windowID: CGWindowID,
        forceDebugSnapshot: Bool
    ) async throws -> CapturedFrame {
        let screenSnapshots = currentScreenSnapshots()
        let windowInfoBounds = windowBoundsFromWindowServer(windowID: windowID)
        if let windowInfoBounds {
            appendDiagnostic("window server bounds \(ScreenCaptureGeometry.rectDescription(windowInfoBounds))")
        } else {
            appendDiagnostic("window server bounds unavailable for windowID=\(windowID)")
        }

        let captureRect = ScreenCaptureGeometry.captureRect(
            windowFrame: windowFrame,
            windowInfoBounds: windowInfoBounds,
            screens: screenSnapshots,
            strategy: captureCoordinateStrategy
        )
        appendDiagnostic("capture image mode \(captureImageMode.rawValue)")

        let cgImage: CGImage
        switch captureImageMode {
        case .belowWindow:
            guard let image = CGWindowListCreateImage(
                captureRect,
                .optionOnScreenBelowWindow,
                windowID,
                [.bestResolution, .boundsIgnoreFraming]
            ) else {
                throw NSError(
                    domain: "CaptureError",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Screen capture failed in below-window mode."]
                )
            }
            cgImage = image
        case .onScreenWithOverlayHidden:
            cgImage = try await captureImageByHidingOverlay(captureRect: captureRect, windowID: windowID)
        }

        var debugInfo = CaptureDebugInfo(
            timestamp: Date(),
            strategy: captureCoordinateStrategy,
            windowID: windowID,
            windowFrame: windowFrame,
            captureRect: captureRect,
            windowInfoBounds: windowInfoBounds,
            screenSnapshots: screenSnapshots,
            artifactDirectory: nil
        )

        let shouldPersistArtifacts = isDebugCaptureEnabled || forceDebugSnapshot
        if shouldPersistArtifacts {
            let artifactDirectory = try writeDebugArtifacts(image: cgImage, debugInfo: debugInfo)
            debugInfo = CaptureDebugInfo(
                timestamp: debugInfo.timestamp,
                strategy: debugInfo.strategy,
                windowID: debugInfo.windowID,
                windowFrame: debugInfo.windowFrame,
                captureRect: debugInfo.captureRect,
                windowInfoBounds: debugInfo.windowInfoBounds,
                screenSnapshots: debugInfo.screenSnapshots,
                artifactDirectory: artifactDirectory
            )
        }

        return CapturedFrame(image: cgImage, debugInfo: debugInfo)
    }

    private func captureImageByHidingOverlay(
        captureRect: CGRect,
        windowID: CGWindowID
    ) async throws -> CGImage {
        let previousAlpha = await MainActor.run { () -> CGFloat in
            let alpha = targetWindow?.alphaValue ?? 1.0
            targetWindow?.alphaValue = 0.0
            return alpha
        }

        // Give WindowServer a moment to commit the hidden overlay state.
        try? await Task.sleep(nanoseconds: 90_000_000)
        defer {
            Task { @MainActor [weak self] in
                self?.targetWindow?.alphaValue = previousAlpha
            }
        }

        if let image = CGWindowListCreateImage(
            captureRect,
            .optionOnScreenOnly,
            kCGNullWindowID,
            [.bestResolution]
        ) {
            return image
        }

        appendDiagnostic("on-screen capture failed, falling back to below-window mode")
        guard let fallbackImage = CGWindowListCreateImage(
            captureRect,
            .optionOnScreenBelowWindow,
            windowID,
            [.bestResolution, .boundsIgnoreFraming]
        ) else {
            throw NSError(
                domain: "CaptureError",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Screen capture failed in on-screen mode."]
            )
        }
        return fallbackImage
    }

    private func currentScreenSnapshots() -> [ScreenSnapshot] {
        NSScreen.screens.enumerated().map { index, screen in
            let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            let screenID = screenNumber?.stringValue ?? "screen-\(index)"
            return ScreenSnapshot(
                id: screenID,
                frame: screen.frame,
                visibleFrame: screen.visibleFrame,
                backingScaleFactor: screen.backingScaleFactor,
                isPrimary: screen.frame.origin == .zero
            )
        }
    }

    private func windowBoundsFromWindowServer(windowID: CGWindowID) -> CGRect? {
        if let descriptions = CGWindowListCreateDescriptionFromArray([windowID] as CFArray)
            as? [[String: Any]],
           let first = descriptions.first,
           let bounds = cgRectFromWindowInfoDictionary(first) {
            return bounds
        }

        guard let onScreenInfo = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID)
                as? [[String: Any]]
        else {
            return nil
        }

        for windowInfo in onScreenInfo {
            guard let number = windowInfo[kCGWindowNumber as String] as? NSNumber,
                  number.uint32Value == windowID
            else {
                continue
            }
            if let bounds = cgRectFromWindowInfoDictionary(windowInfo) {
                return bounds
            }
        }

        return nil
    }

    private func cgRectFromWindowInfoDictionary(_ dictionary: [String: Any]) -> CGRect? {
        if let bounds = dictionary[kCGWindowBounds as String] as? NSDictionary {
            return CGRect(dictionaryRepresentation: bounds)
        }

        if let bounds = dictionary[kCGWindowBounds as String] as? [String: Any] {
            return CGRect(dictionaryRepresentation: bounds as CFDictionary)
        }

        return nil
    }

    private var debugArtifactsRootURL: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("TranslationAppDebug", isDirectory: true)
    }

    private func writeDebugArtifacts(image: CGImage, debugInfo: CaptureDebugInfo) throws -> String {
        let timestamp = ISO8601DateFormatter()
            .string(from: debugInfo.timestamp)
            .replacingOccurrences(of: ":", with: "-")

        let runFolderURL = debugArtifactsRootURL.appendingPathComponent(timestamp, isDirectory: true)
        try FileManager.default.createDirectory(
            at: runFolderURL,
            withIntermediateDirectories: true
        )

        if let pngData = pngData(from: image) {
            let imageURL = runFolderURL.appendingPathComponent("capture.png")
            try pngData.write(to: imageURL, options: .atomic)
        }

        let debugInfoWithPath = CaptureDebugInfo(
            timestamp: debugInfo.timestamp,
            strategy: debugInfo.strategy,
            windowID: debugInfo.windowID,
            windowFrame: debugInfo.windowFrame,
            captureRect: debugInfo.captureRect,
            windowInfoBounds: debugInfo.windowInfoBounds,
            screenSnapshots: debugInfo.screenSnapshots,
            artifactDirectory: runFolderURL.path
        )
        let record = CaptureDebugRecord(debugInfo: debugInfoWithPath)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let jsonData = try encoder.encode(record)
        let jsonURL = runFolderURL.appendingPathComponent("capture-debug.json")
        try jsonData.write(to: jsonURL, options: .atomic)

        return runFolderURL.path
    }

    private func pngData(from image: CGImage) -> Data? {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    private func buildDebugReport(debugInfo: CaptureDebugInfo) -> String {
        var lines: [String] = [
            "captureImageMode=\(captureImageMode.rawValue)",
            "strategy=\(debugInfo.strategy.rawValue)",
            "windowID=\(debugInfo.windowID)",
            "windowFrame=\(ScreenCaptureGeometry.rectDescription(debugInfo.windowFrame))",
            "captureRect=\(ScreenCaptureGeometry.rectDescription(debugInfo.captureRect))"
        ]

        if let bounds = debugInfo.windowInfoBounds {
            lines.append("windowInfoBounds=\(ScreenCaptureGeometry.rectDescription(bounds))")
        } else {
            lines.append("windowInfoBounds=unavailable")
        }

        for screen in debugInfo.screenSnapshots {
            lines.append(
                "screen[\(screen.id)] primary=\(screen.isPrimary) frame=\(ScreenCaptureGeometry.rectDescription(screen.frame)) visible=\(ScreenCaptureGeometry.rectDescription(screen.visibleFrame)) scale=\(screen.backingScaleFactor)"
            )
        }

        if let artifactDirectory = debugInfo.artifactDirectory {
            lines.append("artifactDirectory=\(artifactDirectory)")
        }

        return lines.joined(separator: "\n")
    }

    private func buildHarnessOutcome(
        recognizedSegments: [RecognizedSegment],
        overlays: [TextOverlay],
        debugInfo: CaptureDebugInfo,
        configuration: TranslationConfiguration
    ) -> HarnessOutcome {
        let changedCount = overlays.filter { overlay in
            overlay.originalText
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(
                    overlay.translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
                ) != .orderedSame
        }.count

        let pass = !recognizedSegments.isEmpty && changedCount > 0
        let summary = pass
            ? "Harness PASS: OCR=\(recognizedSegments.count), translated=\(overlays.count), changed=\(changedCount)."
            : "Harness FAIL: OCR=\(recognizedSegments.count), translated=\(overlays.count), changed=\(changedCount)."

        let reportPath = writeHarnessReport(
            recognizedSegments: recognizedSegments,
            overlays: overlays,
            debugInfo: debugInfo,
            configuration: configuration,
            summary: summary
        )
        appendDiagnostic("harness result \(summary)")
        if let reportPath {
            appendDiagnostic("harness report path=\(reportPath)")
        }
        return HarnessOutcome(statusMessage: summary, reportPath: reportPath)
    }

    private func writeHarnessReport(
        recognizedSegments: [RecognizedSegment],
        overlays: [TextOverlay],
        debugInfo: CaptureDebugInfo,
        configuration: TranslationConfiguration,
        summary: String
    ) -> String? {
        let directoryPath = debugInfo.artifactDirectory ?? debugArtifactsRootURL.path
        let directoryURL = URL(fileURLWithPath: directoryPath, isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )

            let report = HarnessRunReport(
                timestamp: ISO8601DateFormatter().string(from: Date()),
                summary: summary,
                provider: configuration.provider.rawValue,
                model: configuration.model,
                captureImageMode: captureImageMode.rawValue,
                sourceLanguageCode: configuration.sourceLanguageCode,
                targetLanguageCode: configuration.targetLanguageCode,
                strategy: debugInfo.strategy.rawValue,
                windowFrame: CodableRect(debugInfo.windowFrame),
                captureRect: CodableRect(debugInfo.captureRect),
                ocrCount: recognizedSegments.count,
                translatedCount: overlays.count,
                changedCount: overlays.filter {
                    $0.originalText.caseInsensitiveCompare($0.translatedText) != .orderedSame
                }.count,
                samplePairs: Array(
                    overlays.prefix(20).map { overlay in
                        HarnessSamplePair(
                            original: overlay.originalText,
                            translated: overlay.translatedText
                        )
                    }
                )
            )

            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(report)
            let fileURL = directoryURL.appendingPathComponent("harness-report.json")
            try data.write(to: fileURL, options: .atomic)
            return fileURL.path
        } catch {
            appendDiagnostic("failed to write harness report: \(error.localizedDescription)")
            return nil
        }
    }

    private func errorStatusMessage(_ error: Error) -> String {
        if let translationError = error as? TranslationServiceError,
           case let .apiError(statusCode, message) = translationError {
            lastProviderErrorMessage = message
            return "Provider error (\(statusCode)). Open Settings for details."
        }
        lastProviderErrorMessage = ""
        return error.localizedDescription
    }

    private func appendDiagnostic(_ message: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        diagnosticsLines.append("[\(timestamp)] \(message)")
        if diagnosticsLines.count > 250 {
            diagnosticsLines.removeFirst(diagnosticsLines.count - 250)
        }
        diagnosticsLogText = diagnosticsLines.joined(separator: "\n")
    }

    private func performOCR(
        on cgImage: CGImage,
        frame: CGRect,
        languageHints: [String]
    ) throws -> [RecognizedSegment] {
        let firstPass = try recognizeTextObservations(
            cgImage: cgImage,
            languages: [],
            usesLanguageCorrection: false
        )
        if !firstPass.isEmpty {
            return mapObservations(firstPass, toFrame: frame)
        }

        appendDiagnostic("OCR first pass detected no text; running enhanced fallback pass")
        guard let enhancedImage = enhancedImageForOCR(from: cgImage) else {
            return []
        }

        let secondPass = try recognizeTextObservations(
            cgImage: enhancedImage,
            languages: languageHints,
            usesLanguageCorrection: true
        )
        return mapObservations(secondPass, toFrame: frame)
    }

    private func recognizeTextObservations(
        cgImage: CGImage,
        languages: [String],
        usesLanguageCorrection: Bool
    ) throws -> [VNRecognizedTextObservation] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = usesLanguageCorrection
        request.recognitionLanguages = languages
        request.minimumTextHeight = 0.012

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])
        return request.results ?? []
    }

    private func mapObservations(
        _ observations: [VNRecognizedTextObservation],
        toFrame frame: CGRect
    ) -> [RecognizedSegment] {
        observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let normalizedBox = observation.boundingBox
            let box = CGRect(
                x: normalizedBox.origin.x * frame.width,
                y: (1 - normalizedBox.origin.y - normalizedBox.height) * frame.height,
                width: normalizedBox.width * frame.width,
                height: normalizedBox.height * frame.height
            )
            let originalText = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !originalText.isEmpty else { return nil }
            return RecognizedSegment(originalText: originalText, boundingBox: box)
        }
    }

    private func enhancedImageForOCR(from cgImage: CGImage) -> CGImage? {
        var image = CIImage(cgImage: cgImage)
        let grayscale = CIFilter.colorControls()
        grayscale.inputImage = image
        grayscale.saturation = 0
        grayscale.contrast = 1.45
        grayscale.brightness = 0.06
        if let output = grayscale.outputImage {
            image = output
        }

        let sharpen = CIFilter.sharpenLuminance()
        sharpen.inputImage = image
        sharpen.sharpness = 0.8
        if let output = sharpen.outputImage {
            image = output
        }

        let transform = CGAffineTransform(scaleX: 1.6, y: 1.6)
        let scaled = image.transformed(by: transform)
        let extent = scaled.extent.integral
        return ciContext.createCGImage(scaled, from: extent)
    }

    private func ocrLanguageHints(configuration: TranslationConfiguration) -> [String] {
        var hints: [String] = []

        let sourceCode = configuration.sourceLanguageCode
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !sourceCode.isEmpty && sourceCode.caseInsensitiveCompare(LanguageCatalog.autoDetectCode) != .orderedSame {
            hints.append(sourceCode)
        }

        let targetCode = configuration.targetLanguageCode
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !targetCode.isEmpty {
            hints.append(targetCode)
        }

        hints.append("en")
        var unique: [String] = []
        var seen: Set<String> = []
        for hint in hints {
            let normalized = hint.replacingOccurrences(of: "_", with: "-")
            if seen.insert(normalized.lowercased()).inserted {
                unique.append(normalized)
            }
        }
        appendDiagnostic("OCR language hints=\(unique.joined(separator: ","))")
        return unique
    }

    private func buildOverlays(
        from segments: [RecognizedSegment],
        configuration: TranslationConfiguration
    ) async throws -> [TextOverlay] {
        let translatedMap = try await translationService.translateBatch(
            texts: segments.map(\.originalText),
            configuration: configuration
        )

        return segments
            .map { segment in
                TextOverlay(
                    originalText: segment.originalText,
                    translatedText: translatedMap[segment.originalText] ?? segment.originalText,
                    boundingBox: segment.boundingBox
                )
            }
            .sorted { lhs, rhs in
                if abs(lhs.boundingBox.minY - rhs.boundingBox.minY) > 2 {
                    return lhs.boundingBox.minY < rhs.boundingBox.minY
                }
                return lhs.boundingBox.minX < rhs.boundingBox.minX
            }
    }

    private func buildTranslationConfiguration() -> TranslationConfiguration {
        TranslationConfiguration(
            provider: selectedProvider,
            apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines),
            model: model.trimmingCharacters(in: .whitespacesAndNewlines),
            sourceLanguageCode: normalizeLanguageCode(sourceLanguageCode, allowAuto: true),
            targetLanguageCode: normalizeLanguageCode(targetLanguageCode, allowAuto: false)
        )
    }

    private func normalizeLanguageCode(_ rawCode: String, allowAuto: Bool) -> String {
        let trimmed = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return allowAuto ? LanguageCatalog.autoDetectCode : ""
        }
        if allowAuto && trimmed.caseInsensitiveCompare(LanguageCatalog.autoDetectCode) == .orderedSame {
            return LanguageCatalog.autoDetectCode
        }
        return trimmed.replacingOccurrences(of: "_", with: "-")
    }
}

private struct RecognizedSegment {
    let originalText: String
    let boundingBox: CGRect
}

private struct HarnessRunReport: Codable {
    let timestamp: String
    let summary: String
    let provider: String
    let model: String
    let captureImageMode: String
    let sourceLanguageCode: String
    let targetLanguageCode: String
    let strategy: String
    let windowFrame: CodableRect
    let captureRect: CodableRect
    let ocrCount: Int
    let translatedCount: Int
    let changedCount: Int
    let samplePairs: [HarnessSamplePair]
}

private struct HarnessSamplePair: Codable {
    let original: String
    let translated: String
}
