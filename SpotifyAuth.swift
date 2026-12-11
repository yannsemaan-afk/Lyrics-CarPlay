import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

/// Spotify sign-in using Authorization Code + PKCE (no client secret needed).
@MainActor
final class SpotifyAuth: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let redirectURI = "carlyrics://callback"
    static let scopes = "user-read-currently-playing user-read-playback-state"

    @Published var clientID: String {
        didSet { UserDefaults.standard.set(clientID.trimmingCharacters(in: .whitespaces), forKey: "clientID") }
    }
    @Published private(set) var isSignedIn = false
    @Published var lastError: String?

    private var accessToken: String?
    private var expiry = Date.distantPast
    private var session: ASWebAuthenticationSession?

    private var refreshToken: String? {
        get { UserDefaults.standard.string(forKey: "refreshToken") }
        set { UserDefaults.standard.set(newValue, forKey: "refreshToken") }
    }

    override init() {
        clientID = UserDefaults.standard.string(forKey: "clientID") ?? ""
        super.init()
        isSignedIn = refreshToken != nil
    }

    // MARK: Sign in / out

    func signIn() {
        lastError = nil
        let id = clientID.trimmingCharacters(in: .whitespaces)
        guard !id.isEmpty else { lastError = "Paste your Spotify Client ID first."; return }

        let verifier = Self.randomString(length: 64)
        var comps = URLComponents(string: "https://accounts.spotify.com/authorize")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: id),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: Self.challenge(for: verifier)),
            URLQueryItem(name: "scope", value: Self.scopes),
        ]

        let s = ASWebAuthenticationSession(url: comps.url!, callbackURLScheme: "carlyrics") { [weak self] url, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.lastError = error.localizedDescription
                    return
                }
                guard let url,
                      let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                        .queryItems?.first(where: { $0.name == "code" })?.value
                else {
                    self.lastError = "Spotify didn't return a login code."
                    return
                }
                do {
                    try await self.tokenRequest([
                        "grant_type": "authorization_code",
                        "code": code,
                        "redirect_uri": Self.redirectURI,
                        "client_id": id,
                        "code_verifier": verifier,
                    ])
                } catch {
                    self.lastError = "Login failed: \(error.localizedDescription)"
                }
            }
        }
        s.presentationContextProvider = self
        s.prefersEphemeralWebBrowserSession = false
        session = s
        s.start()
    }

    func signOut() {
        accessToken = nil
        refreshToken = nil
        expiry = .distantPast
        isSignedIn = false
    }

    // MARK: Tokens

    /// Returns a valid access token, refreshing it when needed.
    func validToken() async throws -> String {
        if let t = accessToken, Date() < expiry { return t }
        guard let rt = refreshToken else { throw URLError(.userAuthenticationRequired) }
        try await tokenRequest([
            "grant_type": "refresh_token",
            "refresh_token": rt,
            "client_id": clientID.trimmingCharacters(in: .whitespaces),
        ])
        guard let t = accessToken else { throw URLError(.userAuthenticationRequired) }
        return t
    }

    func invalidateAccessToken() {
        accessToken = nil
        expiry = .distantPast
    }

    private func tokenRequest(_ params: [String: String]) async throws {
        var req = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = Self.formEncode(params).data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? ""
            // A rejected refresh token means we need a fresh login.
            if params["grant_type"] == "refresh_token" { signOut() }
            throw NSError(domain: "Spotify", code: (resp as? HTTPURLResponse)?.statusCode ?? -1,
                          userInfo: [NSLocalizedDescriptionKey: "Spotify token error: \(body)"])
        }

        struct TokenResponse: Decodable {
            let access_token: String
            let expires_in: Int
            let refresh_token: String?
        }
        let r = try JSONDecoder().decode(TokenResponse.self, from: data)
        accessToken = r.access_token
        expiry = Date().addingTimeInterval(TimeInterval(max(r.expires_in - 60, 30)))
        if let newRT = r.refresh_token { refreshToken = newRT }
        isSignedIn = true
    }

    // MARK: Helpers

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first { $0.isKeyWindow } ?? ASPresentationAnchor()
        }
    }

    private static func randomString(length: Int) -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return String((0..<length).map { _ in chars.randomElement()! })
    }

    private static func challenge(for verifier: String) -> String {
        let hash = SHA256.hash(data: Data(verifier.utf8))
        return Data(hash).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func formEncode(_ params: [String: String]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return params.map { key, value in
            "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value)"
        }.joined(separator: "&")
    }
}
