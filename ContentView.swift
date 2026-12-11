import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var engine: LyricsEngine

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if engine.auth.isSignedIn {
                        Label("Connected to Spotify", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Button("Sign out", role: .destructive) { engine.auth.signOut() }
                    } else {
                        TextField("Spotify Client ID", text: Binding(
                            get: { engine.auth.clientID },
                            set: { engine.auth.clientID = $0 }
                        ))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                        Button("Connect Spotify") { engine.auth.signIn() }
                    }
                    if let err = engine.auth.lastError {
                        Text(err).font(.footnote).foregroundStyle(.red)
                    }
                } header: {
                    Text("Spotify")
                } footer: {
                    if !engine.auth.isSignedIn {
                        Text("Redirect URI in your Spotify app must be exactly: carlyrics://callback")
                    }
                }

                Section("Live lyrics") {
                    Button {
                        engine.running ? engine.stop() : engine.start()
                    } label: {
                        Label(engine.running ? "Stop" : "Start",
                              systemImage: engine.running ? "stop.fill" : "play.fill")
                            .font(.headline)
                    }
                    .disabled(!engine.auth.isSignedIn)

                    LabeledContent("Status", value: engine.status)
                }

                if engine.running {
                    Section("Now") {
                        if let np = engine.nowPlaying {
                            Text("\(np.title) · \(np.artist)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Text(engine.currentLine).font(.title3.bold())
                        if !engine.nextLine.isEmpty {
                            Text(engine.nextLine).foregroundStyle(.secondary)
                        }
                    }

                    Section {
                        Stepper(value: $engine.offset, in: -3...3, step: 0.1) {
                            LabeledContent("Timing", value: String(format: "%+.1fs", engine.offset))
                        }
                    } footer: {
                        Text("Raise it if lyrics appear late, lower it if they appear early.")
                    }
                }
            }
            .navigationTitle("Car Lyrics")
        }
    }
}
