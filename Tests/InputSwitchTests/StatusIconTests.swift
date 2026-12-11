import AppKit
import XCTest
@testable import InputSwitch

final class StatusIconTests: XCTestCase {
    func testBothStatesAreTemplateImagesAtBothPixelDensities() {
        for state in [false, true] {
            let image = StatusIcon.make(active: state)
            XCTAssertTrue(image.isTemplate)
            XCTAssertEqual(image.size, NSSize(width: 18, height: 18))
            XCTAssertEqual(image.representations.map(\.pixelsWide).sorted(), [18, 36])
        }
    }

    func testActiveStateAddsLozengeWithoutFillingArrowStrokes() throws {
        func representation(_ active: Bool) throws -> NSBitmapImageRep {
            try XCTUnwrap(StatusIcon.make(active: active).representations.first { $0.pixelsWide == 36 } as? NSBitmapImageRep)
        }
        let off = try representation(false)
        let on = try representation(true)
        func alpha(_ img: NSBitmapImageRep, _ x: Int, _ y: Int) throws -> CGFloat {
            try XCTUnwrap(img.colorAt(x: x, y: y)).alphaComponent
        }
        // Background beside the arrows is clear when off, solid when on.
        XCTAssertLessThan(try alpha(off, 5, 18), 0.05)
        XCTAssertGreaterThan(try alpha(on, 5, 18), 0.95)
        // A point on the lower arrow shows the reversed alpha, in either image orientation.
        let offArrow = try [14, 15, 20, 21].map { try alpha(off, 18, $0) }.max()!
        let onArrow = try [14, 15, 20, 21].map { try alpha(on, 18, $0) }.min()!
        XCTAssertGreaterThan(offArrow, 0.8)
        XCTAssertLessThan(onArrow, 0.2)
    }
}
