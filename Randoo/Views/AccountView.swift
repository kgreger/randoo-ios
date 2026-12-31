import SwiftUI

struct AccountView: View {
    @Environment(AuthService.self) private var auth
    @Environment(PlanStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                SignInAgainSection()
                Section {
                    LabeledContent("auth.email", value: auth.session?.email ?? "–")
                }
                .listRowBackground(Theme.row)
                Section {
                    Button("auth.signOut", role: .destructive) { store.signOut() }
                        .frame(minHeight: 44)
                    Link("account.manage", destination: AppConfig.webAppURL)
                        .frame(minHeight: 44)
                } footer: {
                    Text("account.manageNote")
                }
                .listRowBackground(Theme.row)
                Section {
                    Text("map.attribution")
                        .font(.footnote)
                        .foregroundStyle(Theme.faint)
                    Link("account.mapCopyright", destination: AppConfig.mapCopyrightURL)
                } header: {
                    Text("account.about")
                }
                .listRowBackground(Theme.row)
                Section("account.legal") {
                    Link("account.privacy", destination: AppConfig.privacyURL)
                    Link("account.imprint", destination: AppConfig.imprintURL)
                    NavigationLink("account.licenses") { LicensesView() }
                    LabeledContent("account.version", value: AppConfig.version)
                }
                .listRowBackground(Theme.row)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("tabs.account")
        }
    }
}
