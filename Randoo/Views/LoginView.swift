import SwiftUI

struct LoginView: View {
    @Environment(AuthService.self) private var auth
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 10) {
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 56)
                        Text("auth.prompt")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                Section {
                    TextField("auth.email", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("auth.password", text: $password)
                        .textContentType(.password)
                        .onSubmit(signIn)
                }
                if let error {
                    Section { Text(error).foregroundStyle(Theme.coral) }
                }
                Section {
                    Button(action: signIn) {
                        HStack {
                            Spacer()
                            if busy { ProgressView().tint(Theme.onCoral) }
                            Text(busy ? "auth.signingIn" : "auth.signIn").fontWeight(.semibold)
                            Spacer()
                        }
                        .frame(minHeight: 44)
                    }
                    .listRowBackground(Theme.coral)
                    .foregroundStyle(Theme.onCoral)
                    .disabled(busy || email.isEmpty || password.isEmpty)
                }
                Section {
                    HStack(spacing: 24) {
                        Link("account.privacy", destination: AppConfig.privacyURL)
                        Link("account.imprint", destination: AppConfig.imprintURL)
                    }
                    // Two links in one row: each reacts to its own tap only.
                    .buttonStyle(.borderless)
                    .font(.footnote)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
        }
    }

    private func signIn() {
        guard !busy, !email.isEmpty, !password.isEmpty else { return }
        busy = true
        error = nil
        Task {
            do {
                try await auth.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
                password = ""
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}
