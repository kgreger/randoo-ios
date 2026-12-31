import Foundation
import Observation

/// The plan list, the cached plans and which one the rider is on.
@MainActor
@Observable
final class PlanStore {
    private let auth: AuthService

    private(set) var summaries: [PlanSummary] = PlanCache.loadList() ?? []
    private(set) var isRefreshing = false
    var listError: String?

    /// Ids of plans saved on the device; changes when one is downloaded.
    private(set) var cachedIds: Set<String> = []
    private(set) var downloading: Set<String> = []

    private static let activeKey = "activePlanId"
    private(set) var activePlanId: String? = UserDefaults.standard.string(forKey: PlanStore.activeKey) {
        didSet { UserDefaults.standard.set(activePlanId, forKey: Self.activeKey) }
    }
    /// New for every ride, so that riding the same plan again starts over
    /// instead of searching for the position around the last known route-km.
    private(set) var rideToken = UUID()

    init(auth: AuthService) {
        self.auth = auth
        refreshCachedIds()
    }

    func refreshList() async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let (plans, raw) = try await PlanAPI(auth: auth).listPlans()
            summaries = plans
            PlanCache.saveList(raw)
            listError = nil
        } catch {
            listError = error.localizedDescription
        }
        refreshCachedIds()
    }

    /// The plan from the device, else downloaded and saved first.
    func plan(id: String, forceDownload: Bool = false) async throws -> Plan {
        if !forceDownload, let data = PlanCache.loadPlanData(id) {
            return try JSONDecoder().decode(Plan.self, from: data)
        }
        downloading.insert(id)
        defer { downloading.remove(id) }
        let data = try await PlanAPI(auth: auth).loadPlanData(id: id)
        let plan = try JSONDecoder().decode(Plan.self, from: data)
        PlanCache.savePlan(data, id: id)
        refreshCachedIds()
        return plan
    }

    func cachedPlan(id: String) -> Plan? {
        guard let data = PlanCache.loadPlanData(id) else { return nil }
        return try? JSONDecoder().decode(Plan.self, from: data)
    }

    /// Riding a plan that is already being ridden just carries on.
    func startRide(_ id: String) {
        guard activePlanId != id else { return }
        activePlanId = id
        rideToken = UUID()
    }

    /// The rider is done with the plan; it stays saved on the device.
    func endRide() {
        activePlanId = nil
        rideToken = UUID()
    }

    /// Signing in again keeps the plans on the device, unless it is a
    /// different account.
    func signIn(email: String, password: String) async throws {
        let previous = auth.session.map { $0.email?.lowercased() ?? "" }
        try await auth.signIn(email: email, password: password)
        if let previous, previous != auth.session?.email?.lowercased() {
            endRide()
            summaries = []
            PlanCache.clearAll()
        }
        await refreshList()
    }

    func signOut() {
        endRide()
        summaries = []
        auth.signOut()
        refreshCachedIds()
    }

    private func refreshCachedIds() {
        cachedIds = Set(summaries.map(\.id).filter(PlanCache.hasPlan))
    }
}
