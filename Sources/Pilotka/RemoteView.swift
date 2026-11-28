import AppKit
import SwiftUI

struct RemoteView: View {
    @EnvironmentObject private var tv: WebOSClient
    @Environment(\.openWindow) private var openWindow
    let inMenuBar: Bool

    @State private var showSetup = false
    @State private var ipInput = ""
    @State private var keyboardActive = false

    var body: some View {
        VStack(spacing: 14) {
            header
            if tv.status == .notConfigured || showSetup {
                setup
            } else {
                remote
            }
            footer
        }
        .padding(16)
        .frame(width: 330)
    }

    // MARK: - Nagłówek

    private var header: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(statusText)
                .font(.callout)
                .lineLimit(2)
            Spacer()
            if tv.status != .notConfigured {
                Button {
                    ipInput = tv.host
                    showSetup.toggle()
                } label: {
                    Image(systemName: showSetup ? "xmark" : "gearshape")
                }
                .buttonStyle(.borderless)
                .help(showSetup ? LocalizedStringKey("Zamknij ustawienia") : LocalizedStringKey("Ustawienia"))
            }
        }
    }

    private var statusText: String {
        switch tv.status {
        case .notConfigured: return String(localized: "Nie skonfigurowano")
        case .disconnected: return String(localized: "Rozłączono")
        case .connecting: return String(localized: "Łączenie z \(tv.host)…")
        case .waitingForPairing: return String(localized: "Zaakceptuj prośbę na telewizorze")
        case .connected: return String(localized: "Połączono z \(tv.host)")
        case .failed(let message): return message
        }
    }

    private var statusColor: Color {
        switch tv.status {
        case .connected: return .green
        case .connecting, .waitingForPairing: return .orange
        case .failed: return .red
        default: return .secondary
        }
    }

    // MARK: - Ustawienia

    private var setup: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Adres IP telewizora")
                .font(.headline)
            TextField("np. 192.168.1.50", text: $ipInput)
                .textFieldStyle(.roundedBorder)
                .onSubmit(pair)
            Button("Połącz i sparuj", action: pair)
                .buttonStyle(.borderedProminent)
                .disabled(ipInput.trimmingCharacters(in: .whitespaces).isEmpty)
            Text("Telewizor musi być włączony. Po kliknięciu zaakceptuj prośbę o połączenie na ekranie TV.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func pair() {
        tv.pair(host: ipInput)
        showSetup = false
    }

    // MARK: - Pilot

    private var remote: some View {
        VStack(spacing: 14) {
            keyboardArea
            // Wszystkie przyciski pilota mają tę samą wielkość: pięć kolumn szerokości
            // Grid.cell. Krzyżak zajmuje trzy środkowe kolumny, więc wszystko się pokrywa.
            VStack(spacing: Grid.spacing * 2) {
            dpad
            HStack(spacing: Grid.spacing) {
                RemoteButton(symbol: "arrow.uturn.backward", help: "Wstecz (Esc)") { tv.send(.button("BACK")) }
                RemoteButton(symbol: "house", help: "Home (⌘H)") { tv.send(.button("HOME")) }
                RemoteButton(symbol: "speaker.minus", help: "Ciszej (⌘↓)") { tv.send(.button("VOLUMEDOWN")) }
                RemoteButton(symbol: "speaker.slash", help: "Wycisz") { tv.send(.button("MUTE")) }
                RemoteButton(symbol: "speaker.plus", help: "Głośniej (⌘↑)") { tv.send(.button("VOLUMEUP")) }
            }
            HStack(spacing: Grid.spacing) {
                Button {
                    paste()
                } label: {
                    Label("Wklej schowek", systemImage: "doc.on.clipboard")
                        .frame(maxWidth: .infinity, minHeight: Grid.labelHeight)
                }
                .help("Wkleja tekst ze schowka Maca do aktywnego pola w TV (⌘V)")
                Button {
                    tv.send(.submit)
                } label: {
                    Label("Zatwierdź", systemImage: "return")
                        .frame(maxWidth: .infinity, minHeight: Grid.labelHeight)
                }
                .help("Enter klawiatury ekranowej, np. uruchamia wyszukiwanie (⌘↩)")
            }
            }
            .controlSize(.large)
            if let error = tv.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if case .failed = tv.status {
                Button("Połącz ponownie") { tv.reconnect() }
            }
        }
    }

    private var keyboardArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(keyboardActive ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.08))
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(keyboardActive ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: 1.5)
            VStack(spacing: 4) {
                Image(systemName: "keyboard")
                    .font(.title2)
                Text(keyboardActive ? LocalizedStringKey("Klawiatura Maca steruje telewizorem") : LocalizedStringKey("Kliknij, aby sterować klawiaturą"))
                    .font(.callout)
                Text("Pisanie trafia do pola tekstowego w TV")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .allowsHitTesting(false)
            KeyCapture(onKey: handleKey, isActive: $keyboardActive)
        }
        .frame(height: 84)
    }

    private var dpad: some View {
        VStack(spacing: Grid.spacing) {
            RemoteButton(symbol: "chevron.up", help: "Góra") { tv.send(.button("UP")) }
            HStack(spacing: Grid.spacing) {
                RemoteButton(symbol: "chevron.left", help: "Lewo") { tv.send(.button("LEFT")) }
                Button {
                    tv.send(.button("ENTER"))
                } label: {
                    Text("OK")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: Grid.labelHeight)
                }
                .frame(width: Grid.cell)
                .help("OK (Enter)")
                RemoteButton(symbol: "chevron.right", help: "Prawo") { tv.send(.button("RIGHT")) }
            }
            RemoteButton(symbol: "chevron.down", help: "Dół") { tv.send(.button("DOWN")) }
        }
    }

    // MARK: - Stopka

    private var footer: some View {
        VStack(spacing: 8) {
            Divider()
            Text("Esc wstecz · ⌘H home · ⌘V wklej\n⌘↩ zatwierdź · ⌘↑ ⌘↓ głośność")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if inMenuBar {
                HStack {
                    Button("Otwórz w oknie") {
                        openWindow(id: "remote")
                        NSApp.activate()
                    }
                    Spacer()
                    Button("Zakończ") { NSApp.terminate(nil) }
                }
                .buttonStyle(.borderless)
                .font(.callout)
            }
        }
    }

    // MARK: - Klawiatura

    private func paste() {
        if let text = NSPasteboard.general.string(forType: .string) {
            tv.send(.text(text))
        }
    }

    /// Zwraca true, jeśli naciśnięcie zostało obsłużone i nie trafi dalej.
    private func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let command = flags.contains(.command)

        switch (event.keyCode, command) {
        case (126, false): tv.send(.button("UP"))
        case (125, false): tv.send(.button("DOWN"))
        case (123, false): tv.send(.button("LEFT"))
        case (124, false): tv.send(.button("RIGHT"))
        case (126, true): tv.send(.button("VOLUMEUP"))
        case (125, true): tv.send(.button("VOLUMEDOWN"))
        case (36, false), (76, false): tv.send(.button("ENTER"))
        case (36, true), (76, true): tv.send(.submit)
        case (51, false): tv.send(.delete(1))
        case (53, _): tv.send(.button("BACK"))
        default:
            if command {
                switch event.charactersIgnoringModifiers?.lowercased() ?? "" {
                case "v": paste()
                case "h": tv.send(.button("HOME"))
                default: return false  // Cmd+W, Cmd+Q itd. działają normalnie
                }
                return true
            }
            if flags.contains(.control) { return false }
            guard let characters = event.characters, !characters.isEmpty,
                characters.unicodeScalars.allSatisfy(isTypeable)
            else { return false }
            tv.send(.text(characters))
        }
        return true
    }

    private func isTypeable(_ scalar: Unicode.Scalar) -> Bool {
        // Pomijamy znaki sterujące i kody klawiszy funkcyjnych AppKit (F1, Home itd.).
        !CharacterSet.controlCharacters.contains(scalar) && !(0xF700...0xF8FF).contains(scalar.value)
    }
}

/// Siatka przycisków pilota. Szerokość panelu 330, marginesy 2 × 16, pięć kolumn z odstępem 8.
private enum Grid {
    static let spacing: CGFloat = 8
    static let cell: CGFloat = 53
    static let labelHeight: CGFloat = 20
}

private struct RemoteButton: View {
    let symbol: String
    let help: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(maxWidth: .infinity, minHeight: Grid.labelHeight)
        }
        .frame(width: Grid.cell)
        .help(help)
    }
}
