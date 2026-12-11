import SwiftUI

struct AccountView: View {
    @Environment(AuthService.self) private var auth
    @Environment(PlanStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("auth.email", value: auth.session?.email ?? "–")
                }
                .listRowBackground(Theme.row)
                Section {
                    Button("auth.signOut", role: .destructive) { store.signOut() }
                        .frame(minHeight: 44)
                }
                .listRowBackground(Theme.row)
                Section {
                    Text("map.attribution")
                        .font(.footnote)
                        .foregroundStyle(Theme.faint)
                } header: {
                    Text("account.about")
                }
                .listRowBackground(Theme.row)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("tabs.account")
        }
    }
}
