import SwiftUI
import AuthenticationServices
import CryptoKit
import SharedKit

/// Optional Sign in with Apple sheet for Widget AI (App Store Guideline 5.1.1).
/// Uses empty requestedScopes so Apple only shares its stable anonymous user ID (`sub`).
struct AppleSignInSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    var resumePaywall: Bool = false

    @State private var currentNonce: String = ""
    @State private var isSigningIn = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x2563EB))
                        .frame(width: 72, height: 72)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: 0x2563EB).opacity(0.12)))
                        .padding(.top, 12)

                    VStack(spacing: 6) {
                        Text("Sign in for Widget AI")
                            .font(.system(size: 24, weight: .bold))
                        Text("Claim \(CreditCost.starterGrant) free starter credits and keep your balance safely synced across reinstalls and devices.")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        benefitRow(icon: "gift.fill", tint: Color(hex: 0x16A34A), text: "\(CreditCost.starterGrant) free starter credits per Apple Account")
                        benefitRow(icon: "lock.shield.fill", tint: Color(hex: 0x2563EB), text: "No email or name requested — anonymous ID only")
                        benefitRow(icon: "arrow.triangle.2.circlepath", tint: Color(hex: 0x7C3AED), text: "Credits stay protected if you reinstall or upgrade")
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .groupedCard()

                    if let errorMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.circle.fill")
                            Text(errorMessage).font(.system(size: 13))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color(hex: 0xDC2626))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xDC2626).opacity(0.12)))
                    }

                    SignInWithAppleButton(.continue) { request in
                        let nonce = Self.randomNonceString()
                        currentNonce = nonce
                        request.requestedScopes = []
                        request.nonce = Self.sha256(nonce)
                    } onCompletion: { result in
                        handleCompletion(result)
                    }
                    .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                    .frame(height: 50)
                    .cornerRadius(13)
                    .disabled(isSigningIn)

                    if isSigningIn {
                        ProgressView("Verifying with Apple…")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }

                    Button("Use Your Own API Key Instead") {
                        coordinator.mode = .byok
                        dismiss()
                        coordinator.path.append(.byokProvider(providerId: "anthropic"))
                    }
                    .secondaryButtonStyle()

                    Text("You can browse templates, customize widgets, and use your own API key without signing in.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(18)
            }
            .navigationTitle("Widget AI Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        }
    }

    private func benefitRow(icon: String, tint: Color, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 24)
            Text(text)
                .font(.system(size: 14, weight: .medium))
        }
    }

    private func handleCompletion(_ result: Result<ASAuthorization, Error>) {
        errorMessage = nil
        switch result {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let identityToken = String(data: tokenData, encoding: .utf8) else {
                errorMessage = "Couldn't complete Apple Sign-In. Please try again."
                return
            }
            let nonce = currentNonce
            isSigningIn = true
            Task { @MainActor in
                defer { isSigningIn = false }
                do {
                    try await coordinator.completeAppleSignIn(
                        identityToken: identityToken,
                        rawNonce: nonce,
                        resumePaywall: resumePaywall
                    )
                    if !resumePaywall {
                        dismiss()
                    }
                } catch {
                    errorMessage = FriendlyError.message(for: error)
                }
            }
        case .failure(let error):
            if let authErr = error as? ASAuthorizationError, authErr.code == .canceled {
                return
            }
            errorMessage = "Couldn't sign in with Apple. Please try again."
        }
    }

    private static func randomNonceString(length: Int = 32) -> String {
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remaining = length
        while remaining > 0 {
            var bytes = [UInt8](repeating: 0, count: 16)
            _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
            for b in bytes where remaining > 0 {
                if b < charset.count {
                    result.append(charset[Int(b)])
                    remaining -= 1
                }
            }
        }
        return result
    }

    private static func sha256(_ input: String) -> String {
        let hash = SHA256.hash(data: Data(input.utf8))
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }
}

#Preview("Apple Sign In") {
    AppleSignInSheet()
        .environment(PreviewSupport.make())
}
