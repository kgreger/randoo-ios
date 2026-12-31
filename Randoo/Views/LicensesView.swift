import SwiftUI

/// The licence texts that have to travel with the app.
struct LicensesView: View {
    private struct Item: Identifiable {
        let name: String
        let file: String
        var id: String { file }

        var text: String {
            Bundle.main.url(forResource: file, withExtension: "txt")
                .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        }
    }

    private let items = [
        Item(name: "MapLibre Native", file: "MapLibre"),
        Item(name: "Outfit", file: "OFL"),
    ]

    var body: some View {
        List(items) { item in
            Section(item.name) {
                Text(verbatim: item.text)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            .listRowBackground(Theme.row)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("account.licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}
