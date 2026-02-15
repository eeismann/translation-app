import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = TranslationViewModel()
    
    var body: some View {
        ZStack {
            if let image = viewModel.capturedImage {
                GeometryReader { geometry in
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                }
                .allowsHitTesting(false) // Ensure clicks pass through if needed
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.06))
                    .overlay(
                        Text("Press Translate to capture text under this window.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                            .padding(.top, 24),
                        alignment: .top
                    )
            }
            
            // The "Zone" Frame (border only, no fill)
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.blue.opacity(0.8), lineWidth: 4)
                .background(Color.clear)
            
            // Scanning Beam Animation
            if viewModel.isTranslating {
                ScanningBeam()
            }
            
            // Text overlays - masking rectangles and translated text
            ForEach(viewModel.textOverlays) { overlay in
                ZStack {
                    // Masking rectangle over the original text
                    Rectangle()
                        .fill(Color.white.opacity(0.95))
                        // Inflate slightly to ensure full occlusion of original text
                        .frame(width: overlay.boundingBox.width + 4, height: overlay.boundingBox.height + 2)
                        .position(
                            x: overlay.boundingBox.midX,
                            y: overlay.boundingBox.midY
                        )
                    
                    // Translated text at the same position
                    Text(overlay.translatedText)
                        .font(.system(size: max(8, overlay.boundingBox.height * 0.7))) // Slightly larger font
                        .foregroundColor(.black)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: overlay.boundingBox.width + 4, height: overlay.boundingBox.height + 2)
                        .position(
                            x: overlay.boundingBox.midX,
                            y: overlay.boundingBox.midY
                        )
                }
            }
            .drawingGroup()
            
            // Header View
            VStack {
                HeaderView(viewModel: viewModel)
                Spacer()
            }
        }
        .background(WindowAccessor { window in
            window?.isOpaque = false
            window?.backgroundColor = .clear
            window?.level = .floating // Keep on top
            window?.hasShadow = false
            window?.styleMask.insert(.fullSizeContentView)
            window?.titleVisibility = .hidden
            window?.titlebarAppearsTransparent = true
            window?.isMovableByWindowBackground = true // Allows dragging by background
            
            // Hide standard window buttons to prevent overlap with custom header
            window?.standardWindowButton(.closeButton)?.isHidden = true
            window?.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window?.standardWindowButton(.zoomButton)?.isHidden = true
            
            DispatchQueue.main.async {
                viewModel.targetWindow = window
            }
        })
        .sheet(isPresented: $viewModel.isSettingsPresented) {
            TranslationSettingsView(viewModel: viewModel)
        }
        .onReceive(NotificationCenter.default.publisher(for: .showTranslationSettings)) { _ in
            viewModel.isSettingsPresented = true
        }

        // Monitor window frame changes for auto-translation
        .background(GeometryReader { geometry in
            Color.clear
                .onChange(of: geometry.frame(in: .global)) { _ in
                    // We need the actual NSWindow frame, not just the view frame
                    // But since the view fills the window, changes here imply window movement/resize
                    viewModel.onWindowFrameChanged()
                }
        })
        .edgesIgnoringSafeArea(.all) // CRITICAL: Ensure view matches window frame exactly for coordinate alignment
    }
}

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let visualEffectView = NSVisualEffectView()
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
        visualEffectView.state = .active
        return visualEffectView
    }
    
    func updateNSView(_ visualEffectView: NSVisualEffectView, context: Context) {
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
    }
}

// Helper to access the underlying NSWindow
struct WindowAccessor: NSViewRepresentable {
    var callback: (NSWindow?) -> Void
    
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            self.callback(view.window)
        }
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}
