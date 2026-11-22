import AppKit

/// Ikona w pasku menu: trójłopatowe śmigło. Obraz szablonowy, więc macOS sam
/// dobiera kolor do jasnego i ciemnego paska menu.
@MainActor
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            // Rysujemy w siatce 24 × 24 i skalujemy do rozmiaru obrazu.
            let scale = NSAffineTransform()
            scale.scale(by: rect.width / 24)
            scale.concat()
            NSColor.black.set()

            for angle in [0.0, 120.0, 240.0] {
                let blade = NSBezierPath(ovalIn: NSRect(x: 9.7, y: 1.7, width: 4.6, height: 9.2))
                var rotation = AffineTransform(translationByX: 12, byY: 12)
                rotation.rotate(byDegrees: angle)
                rotation.translate(x: -12, y: -12)
                blade.transform(using: rotation)
                blade.lineWidth = 1.5
                blade.stroke()
            }

            NSBezierPath(ovalIn: NSRect(x: 10, y: 10, width: 4, height: 4)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Pilotka"
        return image
    }()
}
