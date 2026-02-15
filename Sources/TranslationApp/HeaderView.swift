import SwiftUI

struct HeaderView: View {
    @ObservedObject var viewModel: TranslationViewModel
    
    var body: some View {
        ZStack {
            // Background and Drag Handler
            VisualEffectView(material: .hudWindow, blendingMode: .withinWindow)
                .cornerRadius(12, corners: [.topLeft, .topRight])
            
            WindowDragHandler()
            
            // Content
            HStack(spacing: 8) {
                // Window Controls (Traffic Lights)
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 12, height: 12)
                        .onTapGesture {
                            NSApp.terminate(nil)
                        }
                    
                    Circle()
                        .fill(Color.yellow)
                        .frame(width: 12, height: 12)
                        .onTapGesture {
                            viewModel.targetWindow?.miniaturize(nil)
                        }
                    
                    Circle()
                        .fill(Color.green)
                        .frame(width: 12, height: 12)
                        .onTapGesture {
                            viewModel.targetWindow?.toggleFullScreen(nil)
                        }
                }
                .padding(.leading, 13) // Standard macOS padding is ~13

                Button(action: {
                    viewModel.isSettingsPresented = true
                }) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)

                Text(viewModel.statusMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: {
                    viewModel.clearTranslation()
                }) {
                    Text("Clear")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)

                Button(action: {
                    viewModel.copyToClipboard()
                }) {
                    Text("Copy")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.textOverlays.isEmpty)
                
                // Translate Button
                Button(action: {
                    viewModel.enableTranslation()
                    viewModel.captureAndTranslate()
                }) {
                    Text(viewModel.isTranslating ? "Translating..." : "Translate")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(viewModel.isTranslating ? Color.blue.opacity(0.5) : Color.blue)
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isTranslating)
                .padding(.trailing, 12)
            }
        }
        .frame(height: 38)
    }
}

struct WindowDragHandler: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = DraggableView()
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
    
    class DraggableView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        
        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            // Transparent
            NSColor.clear.set()
            dirtyRect.fill()
        }
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: RectCorner

    func path(in rect: CGRect) -> Path {
        var path = Path()

        let p1 = CGPoint(x: rect.minX, y: corners.contains(.topLeft) ? rect.minY + radius : rect.minY)
        let p2 = CGPoint(x: corners.contains(.topLeft) ? rect.minX + radius : rect.minX, y: rect.minY)
        let p3 = CGPoint(x: corners.contains(.topRight) ? rect.maxX - radius : rect.maxX, y: rect.minY)
        let p4 = CGPoint(x: rect.maxX, y: corners.contains(.topRight) ? rect.minY + radius : rect.minY)

        let p5 = CGPoint(x: rect.maxX, y: corners.contains(.bottomRight) ? rect.maxY - radius : rect.maxY)
        let p6 = CGPoint(x: corners.contains(.bottomRight) ? rect.maxX - radius : rect.maxX, y: rect.maxY)
        let p7 = CGPoint(x: corners.contains(.bottomLeft) ? rect.minX + radius : rect.minX, y: rect.maxY)
        let p8 = CGPoint(x: rect.minX, y: corners.contains(.bottomLeft) ? rect.maxY - radius : rect.maxY)

        path.move(to: p1)
        path.addArc(center: CGPoint(x: p2.x, y: p1.y), radius: radius, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: p3)
        path.addArc(center: CGPoint(x: p3.x, y: p4.y), radius: radius, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: p5)
        path.addArc(center: CGPoint(x: p6.x, y: p5.y), radius: radius, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: p7)
        path.addArc(center: CGPoint(x: p7.x, y: p8.y), radius: radius, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.closeSubpath()

        return path
    }
}

struct RectCorner: OptionSet {
    let rawValue: Int
    static let topLeft = RectCorner(rawValue: 1 << 0)
    static let topRight = RectCorner(rawValue: 1 << 1)
    static let bottomLeft = RectCorner(rawValue: 1 << 2)
    static let bottomRight = RectCorner(rawValue: 1 << 3)
    static let allCorners: RectCorner = [.topLeft, .topRight, .bottomLeft, .bottomRight]
}

extension View {
    func cornerRadius(_ radius: CGFloat, corners: RectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}
