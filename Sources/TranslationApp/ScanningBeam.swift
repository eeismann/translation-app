import SwiftUI

struct ScanningBeam: View {
    @State private var offset: CGFloat = -0.2
    
    var body: some View {
        GeometryReader { geometry in
            Rectangle()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            .blue.opacity(0.0),
                            .blue.opacity(0.5),
                            .blue.opacity(0.8),
                            .blue.opacity(0.5),
                            .blue.opacity(0.0)
                        ]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 60)
                .offset(y: geometry.size.height * offset)
                .onAppear {
                    withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                        offset = 1.2
                    }
                }
        }
        .allowsHitTesting(false) // Pass clicks through
        .clipShape(RoundedRectangle(cornerRadius: 12)) // Match window corner radius
    }
}
