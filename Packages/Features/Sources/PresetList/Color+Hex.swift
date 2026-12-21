import AppKit
import SwiftUI

extension Color {
    /// `#rrggbb`, the way presets store it.
    init?(hex: String) {
        guard hex.count == 7, hex.hasPrefix("#"), let value = UInt32(hex.dropFirst(), radix: 16) else {
            return nil
        }

        self.init(
            red: Double(value >> 16) / 255,
            green: Double(value >> 8 & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    var hex: String? {
        guard let color = NSColor(self).usingColorSpace(.sRGB) else {
            return nil
        }

        let components = [color.redComponent, color.greenComponent, color.blueComponent].map { component in
            Int((min(max(component, 0), 1) * 255).rounded())
        }
        return "#" + components.map({ String(format: "%02x", $0) }).joined()
    }
}
