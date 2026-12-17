import XCTest
@testable import Randoo

final class MapOrientationTests: XCTestCase {
    func test_toggledSwitchesBetweenBoth() {
        XCTAssertEqual(MapOrientation.headingUp.toggled, .northUp)
        XCTAssertEqual(MapOrientation.northUp.toggled, .headingUp)
    }

    /// The value is stored in the settings; renaming a case would reset it.
    func test_rawValuesAreStable() {
        XCTAssertEqual(MapOrientation.headingUp.rawValue, "headingUp")
        XCTAssertEqual(MapOrientation.northUp.rawValue, "northUp")
        XCTAssertEqual(MapOrientation(rawValue: "northUp"), .northUp)
    }
}
