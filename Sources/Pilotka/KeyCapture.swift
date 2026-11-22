import AppKit
import SwiftUI

/// Pole, które po kliknięciu przejmuje klawiaturę Maca i przekazuje naciśnięcia do handlera.
struct KeyCapture: NSViewRepresentable {
    var onKey: (NSEvent) -> Bool
    @Binding var isActive: Bool

    func makeNSView(context: Context) -> CaptureView {
        let view = CaptureView()
        configure(view)
        return view
    }

    func updateNSView(_ view: CaptureView, context: Context) {
        configure(view)
    }

    private func configure(_ view: CaptureView) {
        view.onKey = onKey
        let binding = $isActive
        view.onFocusChange = { focused in
            DispatchQueue.main.async { binding.wrappedValue = focused }
        }
    }
}

final class CaptureView: NSView {
    var onKey: ((NSEvent) -> Bool)?
    var onFocusChange: ((Bool) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Po otwarciu panelu klawiatura od razu steruje telewizorem.
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            window.makeFirstResponder(self)
        }
    }

    override func becomeFirstResponder() -> Bool {
        onFocusChange?(true)
        return true
    }

    override func resignFirstResponder() -> Bool {
        onFocusChange?(false)
        return true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    override func keyDown(with event: NSEvent) {
        if onKey?(event) != true {
            super.keyDown(with: event)
        }
    }

    /// Skróty z Cmd (np. Cmd+V) trafiają tutaj, zanim zobaczy je menu aplikacji.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self,
            event.modifierFlags.contains(.command)
        else { return false }
        return onKey?(event) ?? false
    }
}
