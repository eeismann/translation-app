import Foundation
import CoreGraphics

struct TextOverlay: Identifiable {
    let id = UUID()
    let originalText: String
    let translatedText: String
    let boundingBox: CGRect // Position relative to the window
}
