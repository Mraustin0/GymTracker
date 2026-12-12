import AuthenticationServices
import SwiftUI

/// Sign in with Apple gate with a layered intro: drifting radial glow in the
/// back, floating Canvas particles, staggered brand reveal, breathing button
/// shadow. Writes the stable Apple user identifier into
/// `@AppStorage("userIdentifier")`; `ContentView` watches that to swap between
/// the app tabs and this screen.
struct LoginView: View {
    @AppStorage("userIdentifier") private var userIdentifier: String = ""
    @AppStorage("displayName") private var displayName: String = "Lifter"
    @AppStorage("userEmail") private var userEmail: String = ""

    @State private var revealed = false
    @State private var breath = false
    @State private var isSigningIn = false
    @State private var errorMessage: String?
    @Environment(\.colorScheme) private var colorScheme

    private let brandText = "GymTracker"

    var body: some View {
        ZStack {
            AppColors.bg.ignoresSafeArea()
            glow
            particles
            content
            if isSigningIn {
                signingInOverlay
            }
        }
        .onAppear { startAnimations() }
        .alert(
            "Could not sign in",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Background layers

    /// Two slow-drifting radial blobs that give the dark bg some depth. One
    /// white-ish, one orange tint to echo the streak flame on Home.
    private var glow: some View {
        ZStack {
            RadialGradient(
                colors: [AppColors.text.opacity(0.18), .clear],
                center: breath ? UnitPoint(x: 0.8, y: 0.15) : UnitPoint(x: 0.15, y: 0.8),
                startRadius: 10,
                endRadius: 500
            )
            .blur(radius: 40)

            RadialGradient(
                colors: [Color.orange.opacity(0.08), .clear],
                center: breath ? UnitPoint(x: 0.1, y: 0.4) : UnitPoint(x: 0.9, y: 0.6),
                startRadius: 10,
                endRadius: 400
            )
            .blur(radius: 60)
        }
        .ignoresSafeArea()
    }

    /// 40 dots drifting on sine/cosine paths at 30 fps. Pure decoration, taps
    /// pass through.
    private var particles: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: false)) { context in
            Canvas { ctx, size in
                let t = context.date.timeIntervalSinceReferenceDate
                for i in 0..<40 {
                    let phase = Double(i) * 0.37
                    let x = size.width * 0.5
                        + CGFloat(sin(t * 0.2 + phase)) * size.width * 0.45
                    let y = size.height * 0.5
                        + CGFloat(cos(t * 0.15 + phase * 1.3)) * size.height * 0.45
                    let r = 1.0 + sin(t * 0.8 + phase * 2) * 0.5
                    let opacity = 0.15 + (sin(t * 0.6 + phase) + 1) * 0.12
                    ctx.fill(
                        Circle().path(
                            in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                        ),
                        with: .color(.white.opacity(opacity))
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: Foreground

    private var content: some View {
        VStack {
            Spacer()
            hero
            Spacer()
            featuresRow
            VStack(spacing: 12) {
                appleButton
                Text("Your Apple identifier stays on this device.")
                    .font(.mono(10))
                    .foregroundStyle(AppColors.muted)
                    .multilineTextAlignment(.center)
                guestButton
            }
            .padding(.bottom, 64)
        }
        .padding(.horizontal, 32)
    }

    private var hero: some View {
        VStack(spacing: 20) {
            icon
            brand
            Text("Log your lifts. Build a streak.")
                .font(.system(size: 15))
                .foregroundStyle(AppColors.muted)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 10)
                .animation(.easeOut(duration: 0.6).delay(0.8), value: revealed)
        }
    }

    private var icon: some View {
        Image(systemName: "dumbbell.fill")
            .font(.system(size: 64, weight: .bold))
            .foregroundStyle(AppColors.text)
            .shadow(
                color: AppColors.text.opacity(breath ? 0.4 : 0.15),
                radius: breath ? 32 : 12
            )
            .scaleEffect(revealed ? 1 : 0.85)
            .opacity(revealed ? 1 : 0)
            .animation(.spring(duration: 0.8).delay(0.1), value: revealed)
    }

    /// Per-letter reveal: each character slides up + fades in with a 0.04 s
    /// delay step so the brand types itself on.
    private var brand: some View {
        HStack(spacing: 0) {
            ForEach(Array(brandText.enumerated()), id: \.offset) { index, char in
                Text(String(char))
                    .font(.system(size: 44, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(AppColors.text)
                    .opacity(revealed ? 1 : 0)
                    .offset(y: revealed ? 0 : 24)
                    .animation(
                        .spring(duration: 0.5)
                            .delay(0.3 + Double(index) * 0.04),
                        value: revealed
                    )
            }
        }
    }

    private var featuresRow: some View {
        HStack(spacing: 10) {
            feature(icon: "list.bullet.rectangle.fill", title: "Routines")
            feature(icon: "flame.fill", title: "Streaks")
            feature(icon: "chart.bar.fill", title: "History")
        }
        .opacity(revealed ? 1 : 0)
        .offset(y: revealed ? 0 : 20)
        .animation(.spring(duration: 0.7).delay(1.0), value: revealed)
    }

    private func feature(icon: String, title: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(AppColors.text)
            Text(title)
                .font(.mono(10))
                .foregroundStyle(AppColors.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(AppColors.surface.opacity(0.6), in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14).strokeBorder(AppColors.border, lineWidth: 0.5)
        }
    }

    private var appleButton: some View {
        SignInWithAppleButton(
            .signIn,
            onRequest: { request in
                request.requestedScopes = [.fullName, .email]
                isSigningIn = true
            },
            onCompletion: { result in
                isSigningIn = false
                handle(result)
            }
        )
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: 52)
        .cornerRadius(14)
        .shadow(
            color: AppColors.text.opacity(breath ? 0.3 : 0.1),
            radius: breath ? 22 : 8
        )
        .scaleEffect(revealed ? 1 : 0.95)
        .opacity(revealed ? 1 : 0)
        .animation(.spring(duration: 0.7).delay(1.2), value: revealed)
        .disabled(isSigningIn)
    }

    /// Full-screen dim + spinner shown between the Apple sheet dismissing and
    /// `ContentView` noticing the new userIdentifier. Short-lived but makes
    /// the handoff feel intentional.
    private var signingInOverlay: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(AppColors.text)
                Text("Signing in…")
                    .font(.mono(12))
                    .foregroundStyle(AppColors.muted)
            }
            .padding(24)
            .background(AppColors.surface, in: .rect(cornerRadius: 14))
        }
        .transition(.opacity)
    }

    /// Lets you skip Apple when iCloud isn't set up (simulator) or when the
    /// user just wants to try the app. Writes a stable guest ID so Settings'
    /// Sign out still resets state properly.
    private var guestButton: some View {
        Button {
            signInAsGuest()
        } label: {
            Text("Continue as guest")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColors.text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(AppColors.border)
                }
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
        .opacity(revealed ? 1 : 0)
        .animation(.easeOut(duration: 0.5).delay(1.3), value: revealed)
    }

    private func signInAsGuest() {
        userIdentifier = "guest-local"
        displayName = "Guest"
        userEmail = ""
    }

    // MARK: Lifecycle

    private func startAnimations() {
        revealed = true
        withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
            breath = true
        }
    }

    private func handle(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential
            else { return }
            userIdentifier = credential.user

            // `fullName` and `email` arrive on first sign-in only; keep what
            // we get, leave existing values in place otherwise.
            if let name = credential.fullName {
                let formatted = PersonNameComponentsFormatter().string(from: name)
                if !formatted.isEmpty { displayName = formatted }
            }
            if let email = credential.email {
                userEmail = email
            }

        case .failure(let error):
            // User cancel isn't really an error, don't alarm them.
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    LoginView()
        .preferredColorScheme(.dark)
}
