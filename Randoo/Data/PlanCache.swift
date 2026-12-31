import Foundation

/// Plans as JSON files in Application Support, so a plan opens without a
/// network. Files hold the server's response unchanged.
enum PlanCache {
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appending(path: "plans", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static var listFile: URL { directory.appending(path: "index.json") }
    private static func planFile(_ id: String) -> URL { directory.appending(path: "\(id).json") }

    static func saveList(_ data: Data) { try? data.write(to: listFile, options: .atomic) }

    static func loadList() -> [PlanSummary]? {
        guard let data = try? Data(contentsOf: listFile) else { return nil }
        return try? JSONDecoder().decode([PlanSummary].self, from: data)
    }

    static func savePlan(_ data: Data, id: String) {
        try? data.write(to: planFile(id), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func loadPlanData(_ id: String) -> Data? { try? Data(contentsOf: planFile(id)) }

    static func hasPlan(_ id: String) -> Bool { FileManager.default.fileExists(atPath: planFile(id).path) }

    static func deletePlan(_ id: String) { try? FileManager.default.removeItem(at: planFile(id)) }

    static func clearAll() { try? FileManager.default.removeItem(at: directory) }
}
