import SwiftUI

@main
struct RandooApp: App {
    @State private var auth: AuthService
    @State private var plans: PlanStore

    init() {
        Fonts.setUp()
        let auth = AuthService()
        _auth = State(initialValue: auth)
        _plans = State(initialValue: PlanStore(auth: auth))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(auth)
                .environment(plans)
                .tint(Theme.coral)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @Environment(AuthService.self) private var auth

    var body: some View {
        if auth.isSignedIn {
            MainTabs()
        } else {
            LoginView()
        }
    }
}

struct MainTabs: View {
    @Environment(PlanStore.self) private var store
    @State private var tab: Tab = .plans

    enum Tab { case plans, ride, account }

    var body: some View {
        TabView(selection: $tab) {
            PlansView(onRide: { tab = .ride })
                .tabItem { Label("tabs.plans", systemImage: "list.bullet") }
                .tag(Tab.plans)
            RideTab(isActive: tab == .ride, onShowPlans: { tab = .plans })
                .tabItem { Label("tabs.ride", systemImage: "bicycle") }
                .tag(Tab.ride)
            AccountView()
                .tabItem { Label("tabs.account", systemImage: "person.crop.circle") }
                .tag(Tab.account)
        }
        .onAppear {
            // Opening the app mid-ride goes straight to the map.
            if store.activePlanId != nil { tab = .ride }
        }
    }
}
