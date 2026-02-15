import SwiftUI

struct TranslationSettingsView: View {
    @ObservedObject var viewModel: TranslationViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Translation Settings")
                    .font(.system(size: 20, weight: .bold))

                VStack(alignment: .leading, spacing: 12) {
                    Picker("Provider", selection: $viewModel.selectedProvider) {
                        ForEach(TranslationProvider.allCases) { provider in
                            Text(provider.rawValue).tag(provider)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 8) {
                        SecureField("API key", text: $viewModel.apiKey)
                            .textFieldStyle(.roundedBorder)
                        Button("Get API key") {
                            viewModel.openAPIKeyPage()
                        }
                    }

                    TextField("Model", text: $viewModel.model)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Text("Recommended: \(viewModel.selectedProvider.defaultModel)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("Use recommended model") {
                            viewModel.model = viewModel.selectedProvider.defaultModel
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.blue)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Menu("Quick pick source: \(LanguageCatalog.displayName(for: viewModel.sourceLanguageCode, allowAuto: true))") {
                            Button("Auto Detect") {
                                viewModel.setSourceLanguageCode(LanguageCatalog.autoDetectCode)
                            }
                            Divider()
                            ForEach(LanguageCatalog.options) { option in
                                Button(option.displayLabel) {
                                    viewModel.setSourceLanguageCode(option.code)
                                }
                            }
                        }
                        TextField("Source language code (or auto)", text: $viewModel.sourceLanguageCode)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Menu("Quick pick target: \(LanguageCatalog.displayName(for: viewModel.targetLanguageCode, allowAuto: false))") {
                            ForEach(LanguageCatalog.options) { option in
                                Button(option.displayLabel) {
                                    viewModel.setTargetLanguageCode(option.code)
                                }
                            }
                        }
                        TextField("Target language code", text: $viewModel.targetLanguageCode)
                            .textFieldStyle(.roundedBorder)
                    }

                    Text("You can use any API-supported ISO/BCP-47 language code. Quick picks are provided for convenience.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Capture Debugger")
                        .font(.system(size: 14, weight: .semibold))

                    Toggle("Save debug artifacts (PNG + JSON)", isOn: $viewModel.isDebugCaptureEnabled)

                    Picker("Image capture mode", selection: $viewModel.captureImageMode) {
                        ForEach(CaptureImageMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)

                    Picker("Coordinate strategy", selection: $viewModel.captureCoordinateStrategy) {
                        ForEach(CaptureCoordinateStrategy.allCases) { strategy in
                            Text(strategy.displayName).tag(strategy)
                        }
                    }
                    .pickerStyle(.menu)

                    HStack(spacing: 8) {
                        Button("Run debug capture") {
                            viewModel.runDebugCapture()
                        }
                        .disabled(viewModel.isTranslating)

                        Button("Open debug folder") {
                            viewModel.openDebugArtifactsFolder()
                        }

                        Button("Copy debug report") {
                            viewModel.copyDebugReportToClipboard()
                        }
                        .disabled(viewModel.lastCaptureDebugInfo == nil)
                    }

                    if let debugInfo = viewModel.lastCaptureDebugInfo {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Last strategy: \(debugInfo.strategy.displayName)")
                            Text("Window frame: \(ScreenCaptureGeometry.rectDescription(debugInfo.windowFrame))")
                            Text("Capture rect: \(ScreenCaptureGeometry.rectDescription(debugInfo.captureRect))")
                            if let bounds = debugInfo.windowInfoBounds {
                                Text("Window info bounds: \(ScreenCaptureGeometry.rectDescription(bounds))")
                            } else {
                                Text("Window info bounds: unavailable")
                            }
                            Text("Detected screens: \(debugInfo.screenSnapshots.count)")
                            if let artifactDirectory = debugInfo.artifactDirectory {
                                Text("Artifacts: \(artifactDirectory)")
                                    .textSelection(.enabled)
                            }
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Translation Harness")
                        .font(.system(size: 14, weight: .semibold))

                    HStack(spacing: 8) {
                        Button("Run provider smoke test") {
                            viewModel.runProviderSmokeTest()
                        }
                        .disabled(viewModel.isTranslating)

                        Button("Run end-to-end harness") {
                            viewModel.runEndToEndHarness()
                        }
                        .disabled(viewModel.isTranslating)

                        Button("Copy diagnostics") {
                            viewModel.copyDiagnosticsToClipboard()
                        }

                        Button("Clear diagnostics") {
                            viewModel.clearDiagnostics()
                        }
                    }

                    Text("Last harness result: \(viewModel.lastHarnessSummary)")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    if let reportPath = viewModel.lastHarnessReportPath {
                        Text("Harness report: \(reportPath)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }

                    if !viewModel.lastProviderErrorMessage.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Provider Error Detail")
                                .font(.system(size: 11, weight: .semibold))
                            ScrollView {
                                Text(viewModel.lastProviderErrorMessage)
                                    .font(.system(size: 11, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                            }
                            .frame(minHeight: 80, maxHeight: 140)
                            .background(Color.black.opacity(0.05))
                            .cornerRadius(8)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Diagnostics Log")
                            .font(.system(size: 11, weight: .semibold))
                        ScrollView {
                            Text(viewModel.diagnosticsLogText.isEmpty ? "No diagnostics yet." : viewModel.diagnosticsLogText)
                                .font(.system(size: 11, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(minHeight: 140, maxHeight: 240)
                        .background(Color.black.opacity(0.05))
                        .cornerRadius(8)
                    }
                }

                HStack {
                    Spacer()
                    Button("Done") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
            .frame(minWidth: 560)
        }
        .frame(minWidth: 640, minHeight: 640)
    }
}
