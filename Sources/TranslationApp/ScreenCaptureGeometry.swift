import Foundation
import CoreGraphics

enum CaptureCoordinateStrategy: String, CaseIterable, Identifiable {
    case windowInfoBounds = "Window Info Bounds"
    case primaryDisplayHeight = "Primary Display Height"
    case desktopUnion = "Desktop Union"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .windowInfoBounds:
            return "Use CGWindow Bounds (Recommended)"
        case .primaryDisplayHeight:
            return "Use Primary Display Height"
        case .desktopUnion:
            return "Use Desktop Union Height"
        }
    }
}

enum CaptureImageMode: String, CaseIterable, Identifiable {
    case onScreenWithOverlayHidden = "On Screen (Hide Overlay)"
    case belowWindow = "Below Window"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .onScreenWithOverlayHidden:
            return "On Screen (Hide Overlay) - Recommended"
        case .belowWindow:
            return "Below Window (Legacy)"
        }
    }
}

struct ScreenSnapshot: Equatable {
    let id: String
    let frame: CGRect
    let visibleFrame: CGRect
    let backingScaleFactor: CGFloat
    let isPrimary: Bool
}

struct CaptureDebugInfo: Equatable {
    let timestamp: Date
    let strategy: CaptureCoordinateStrategy
    let windowID: CGWindowID
    let windowFrame: CGRect
    let captureRect: CGRect
    let windowInfoBounds: CGRect?
    let screenSnapshots: [ScreenSnapshot]
    let artifactDirectory: String?
}

enum ScreenCaptureGeometry {
    static func captureRect(
        windowFrame: CGRect,
        windowInfoBounds: CGRect?,
        screens: [ScreenSnapshot],
        strategy: CaptureCoordinateStrategy
    ) -> CGRect {
        switch strategy {
        case .windowInfoBounds:
            if let windowInfoBounds {
                return windowInfoBounds
            }
            // If the window server bounds are unavailable, desktop-union coordinates are
            // the safest fallback for mixed monitor topologies (above/below/tall displays).
            return desktopUnionRect(windowFrame: windowFrame, screens: screens)
        case .primaryDisplayHeight:
            return primaryDisplayRect(windowFrame: windowFrame, screens: screens)
        case .desktopUnion:
            return desktopUnionRect(windowFrame: windowFrame, screens: screens)
        }
    }

    static func rectDescription(_ rect: CGRect) -> String {
        "x=\(roundToOne(rect.minX)) y=\(roundToOne(rect.minY)) w=\(roundToOne(rect.width)) h=\(roundToOne(rect.height))"
    }

    private static func primaryDisplayRect(windowFrame: CGRect, screens: [ScreenSnapshot]) -> CGRect {
        let primaryDisplayHeight = screens
            .first(where: { $0.isPrimary })?
            .frame.height
            ?? screens.first?.frame.height
            ?? windowFrame.maxY
        let flippedY = primaryDisplayHeight - windowFrame.maxY
        return CGRect(
            x: windowFrame.minX,
            y: flippedY,
            width: windowFrame.width,
            height: windowFrame.height
        )
    }

    private static func desktopUnionRect(windowFrame: CGRect, screens: [ScreenSnapshot]) -> CGRect {
        let unionFrame = screens
            .map(\.frame)
            .reduce(CGRect.null) { partial, frame in
                partial.union(frame)
            }
        let maxY = unionFrame.isNull ? windowFrame.maxY : unionFrame.maxY
        let flippedY = maxY - windowFrame.maxY
        return CGRect(
            x: windowFrame.minX,
            y: flippedY,
            width: windowFrame.width,
            height: windowFrame.height
        )
    }

    private static func roundToOne(_ value: CGFloat) -> String {
        String(format: "%.1f", Double(value))
    }
}

struct CaptureDebugRecord: Codable {
    let timestamp: String
    let strategy: String
    let windowID: UInt32
    let windowFrame: CodableRect
    let captureRect: CodableRect
    let windowInfoBounds: CodableRect?
    let screens: [CaptureDebugScreenRecord]
    let artifactDirectory: String?

    init(debugInfo: CaptureDebugInfo) {
        timestamp = ISO8601DateFormatter().string(from: debugInfo.timestamp)
        strategy = debugInfo.strategy.rawValue
        windowID = debugInfo.windowID
        windowFrame = CodableRect(debugInfo.windowFrame)
        captureRect = CodableRect(debugInfo.captureRect)
        windowInfoBounds = debugInfo.windowInfoBounds.map(CodableRect.init)
        screens = debugInfo.screenSnapshots.map(CaptureDebugScreenRecord.init)
        artifactDirectory = debugInfo.artifactDirectory
    }
}

struct CaptureDebugScreenRecord: Codable {
    let id: String
    let frame: CodableRect
    let visibleFrame: CodableRect
    let backingScaleFactor: Double
    let isPrimary: Bool

    init(screen: ScreenSnapshot) {
        id = screen.id
        frame = CodableRect(screen.frame)
        visibleFrame = CodableRect(screen.visibleFrame)
        backingScaleFactor = Double(screen.backingScaleFactor)
        isPrimary = screen.isPrimary
    }
}

struct CodableRect: Codable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(_ rect: CGRect) {
        x = Double(rect.origin.x)
        y = Double(rect.origin.y)
        width = Double(rect.size.width)
        height = Double(rect.size.height)
    }
}
