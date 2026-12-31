import Foundation

enum PlanAPIError: LocalizedError {
    case signedOut
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .signedOut: String(localized: "auth.signedOut")
        case .http(let status, let body): "HTTP \(status): \(body)"
        }
    }
}

/// Reads plans through PostgREST with the signed-in user's token; row level
/// security limits the rows to the user's own.
@MainActor
struct PlanAPI {
    let auth: AuthService

    func listPlans() async throws -> (plans: [PlanSummary], raw: Data) {
        let data = try await get([
            URLQueryItem(name: "select", value: "id,name,category_ids,radius_m,poi_count,updated_at,routes(id,name,distance_m)"),
            URLQueryItem(name: "order", value: "updated_at.desc"),
        ])
        return (try JSONDecoder().decode([PlanSummary].self, from: data), data)
    }

    /// The full plan as the raw response, so it can be cached as is.
    func loadPlanData(id: String) async throws -> Data {
        try await get([
            URLQueryItem(name: "select", value: "id,name,category_ids,radius_m,pois,excluded_poi_ids,hide_excluded,type_overrides,routes(id,name,gpx)"),
            URLQueryItem(name: "id", value: "eq.\(id)"),
        ], single: true)
    }

    private func get(_ query: [URLQueryItem], single: Bool = false) async throws -> Data {
        guard let token = try await auth.validAccessToken() else { throw PlanAPIError.signedOut }
        var components = URLComponents(
            url: AppConfig.supabaseURL.appending(path: "rest/v1/plans"), resolvingAgainstBaseURL: false)!
        components.queryItems = query
        var request = URLRequest(url: components.url!)
        request.setValue(AppConfig.supabaseKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(single ? "application/vnd.pgrst.object+json" : "application/json",
                         forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            if status == 401 { auth.rejectSession(); throw PlanAPIError.signedOut }
            throw PlanAPIError.http(status, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }
}
