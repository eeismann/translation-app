import XCTest
@testable import TranslationApp

final class ScreenCaptureGeometryTests: XCTestCase {
    func testWindowInfoBoundsStrategyUsesWindowServerBoundsWhenAvailable() {
        let screens = makeScreens()
        let windowFrame = CGRect(x: 300, y: 200, width: 600, height: 300)
        let windowInfoBounds = CGRect(x: 310, y: 420, width: 600, height: 300)

        let captureRect = ScreenCaptureGeometry.captureRect(
            windowFrame: windowFrame,
            windowInfoBounds: windowInfoBounds,
            screens: screens,
            strategy: .windowInfoBounds
        )

        XCTAssertEqual(captureRect, windowInfoBounds)
    }

    func testPrimaryDisplayHeightStrategyHandlesSecondaryDisplayAbovePrimary() {
        let screens = [
            ScreenSnapshot(
                id: "primary",
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 0, y: 0, width: 1920, height: 1050),
                backingScaleFactor: 2,
                isPrimary: true
            ),
            ScreenSnapshot(
                id: "secondary-top",
                frame: CGRect(x: 0, y: 1080, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 0, y: 1080, width: 1920, height: 1050),
                backingScaleFactor: 2,
                isPrimary: false
            )
        ]
        let windowFrame = CGRect(x: 500, y: 1450, width: 400, height: 200)

        let captureRect = ScreenCaptureGeometry.captureRect(
            windowFrame: windowFrame,
            windowInfoBounds: nil,
            screens: screens,
            strategy: .primaryDisplayHeight
        )

        XCTAssertEqual(captureRect.origin.x, 500, accuracy: 0.001)
        XCTAssertEqual(captureRect.origin.y, -570, accuracy: 0.001)
        XCTAssertEqual(captureRect.width, 400, accuracy: 0.001)
        XCTAssertEqual(captureRect.height, 200, accuracy: 0.001)
    }

    func testDesktopUnionStrategyUsesUnionMaxYForComplexLayouts() {
        let screens = [
            ScreenSnapshot(
                id: "primary",
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 0, y: 0, width: 1920, height: 1050),
                backingScaleFactor: 2,
                isPrimary: true
            ),
            ScreenSnapshot(
                id: "secondary-top",
                frame: CGRect(x: 1920, y: 1080, width: 2560, height: 1440),
                visibleFrame: CGRect(x: 1920, y: 1080, width: 2560, height: 1400),
                backingScaleFactor: 2,
                isPrimary: false
            )
        ]
        let windowFrame = CGRect(x: 2100, y: 1900, width: 500, height: 220)

        let captureRect = ScreenCaptureGeometry.captureRect(
            windowFrame: windowFrame,
            windowInfoBounds: nil,
            screens: screens,
            strategy: .desktopUnion
        )

        // Union maxY = 2520, so y = 2520 - (1900 + 220) = 400
        XCTAssertEqual(captureRect.origin.x, 2100, accuracy: 0.001)
        XCTAssertEqual(captureRect.origin.y, 400, accuracy: 0.001)
        XCTAssertEqual(captureRect.width, 500, accuracy: 0.001)
        XCTAssertEqual(captureRect.height, 220, accuracy: 0.001)
    }

    func testWindowInfoStrategyFallsBackToDesktopUnionWhenBoundsUnavailable() {
        let screens = makeScreens()
        let windowFrame = CGRect(x: 400, y: 300, width: 700, height: 350)

        let captureRect = ScreenCaptureGeometry.captureRect(
            windowFrame: windowFrame,
            windowInfoBounds: nil,
            screens: screens,
            strategy: .windowInfoBounds
        )

        // Union maxY = 1440, so y = 1440 - (300 + 350) = 790
        XCTAssertEqual(captureRect.origin.x, 400, accuracy: 0.001)
        XCTAssertEqual(captureRect.origin.y, 790, accuracy: 0.001)
        XCTAssertEqual(captureRect.width, 700, accuracy: 0.001)
        XCTAssertEqual(captureRect.height, 350, accuracy: 0.001)
    }

    private func makeScreens() -> [ScreenSnapshot] {
        [
            ScreenSnapshot(
                id: "primary",
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 0, y: 0, width: 1920, height: 1050),
                backingScaleFactor: 2,
                isPrimary: true
            ),
            ScreenSnapshot(
                id: "secondary-right",
                frame: CGRect(x: 1920, y: 0, width: 2560, height: 1440),
                visibleFrame: CGRect(x: 1920, y: 0, width: 2560, height: 1400),
                backingScaleFactor: 2,
                isPrimary: false
            )
        ]
    }
}
