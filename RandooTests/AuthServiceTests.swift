import XCTest
@testable import Randoo

@MainActor
final class AuthServiceTests: XCTestCase {
    private let key = "needsSignIn"
    private var saved = false

    override func setUp() async throws {
        saved = UserDefaults.standard.bool(forKey: key)
        UserDefaults.standard.removeObject(forKey: key)
    }

    override func tearDown() async throws {
        UserDefaults.standard.set(saved, forKey: key)
    }

    func test_refusedSessionKeepsThePlansAndSurvivesARestart() async throws {
        let id = "test-\(UUID().uuidString)"
        PlanCache.savePlan(Data("{}".utf8), id: id)
        defer { PlanCache.deletePlan(id) }

        let auth = AuthService()
        auth.rejectSession()

        XCTAssertTrue(AuthService().needsSignIn)
        XCTAssertTrue(PlanCache.hasPlan(id))
        let token = try await auth.validAccessToken()
        XCTAssertNil(token)
    }
}
