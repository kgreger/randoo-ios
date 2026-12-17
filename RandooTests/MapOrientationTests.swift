import XCTest
@testable import Randoo

final class MapOrientationTests: XCTestCase {
    func test_northUpMapTurnsToDirectionOfTravel() {
        XCTAssertEqual(MapOrientation.next(mapDirection: 0, followingCourse: false), .headingUp)
        XCTAssertEqual(MapOrientation.next(mapDirection: 359.8, followingCourse: false), .headingUp)
    }

    func test_followingCourseGoesNorthUp() {
        XCTAssertEqual(MapOrientation.next(mapDirection: 90, followingCourse: true), .northUp)
        // Riding due north: the map shows north up but follows the course.
        XCTAssertEqual(MapOrientation.next(mapDirection: 0, followingCourse: true), .northUp)
    }

    func test_mapTurnedByHandGoesNorthUp() {
        XCTAssertEqual(MapOrientation.next(mapDirection: 37, followingCourse: false), .northUp)
        XCTAssertEqual(MapOrientation.next(mapDirection: 2, followingCourse: false), .northUp)
    }

    /// The value is stored in the settings; renaming a case would reset it.
    func test_rawValuesAreStable() {
        XCTAssertEqual(MapOrientation.headingUp.rawValue, "headingUp")
        XCTAssertEqual(MapOrientation.northUp.rawValue, "northUp")
        XCTAssertEqual(MapOrientation(rawValue: "northUp"), .northUp)
    }
}
