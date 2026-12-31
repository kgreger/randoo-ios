import XCTest
@testable import Randoo

@MainActor
final class PlanStoreTests: XCTestCase {
    private let key = "activePlanId"
    private var saved: String?

    override func setUp() async throws {
        saved = UserDefaults.standard.string(forKey: key)
        UserDefaults.standard.removeObject(forKey: key)
    }

    override func tearDown() async throws {
        UserDefaults.standard.set(saved, forKey: key)
    }

    func test_endedRideStaysEndedAfterRestart() {
        let store = PlanStore(auth: AuthService())
        store.startRide("a")
        XCTAssertEqual(PlanStore(auth: AuthService()).activePlanId, "a")

        store.endRide()
        XCTAssertNil(store.activePlanId)
        XCTAssertNil(PlanStore(auth: AuthService()).activePlanId)
    }

    func test_ridingTheSamePlanAgainIsANewRide() {
        let store = PlanStore(auth: AuthService())
        store.startRide("a")
        let first = store.rideToken

        store.startRide("a")
        XCTAssertEqual(store.rideToken, first, "carrying on is the same ride")

        store.endRide()
        store.startRide("a")
        XCTAssertNotEqual(store.rideToken, first)
    }
}
