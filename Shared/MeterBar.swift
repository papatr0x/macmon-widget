import SwiftUI

/// The proportional fill bar used for every metric, in both the app and the
/// widget, so the two surfaces render identically from one implementation.
///
/// The fill is a full-width capsule scaled horizontally rather than a
/// `GeometryReader` measuring its parent. `GeometryReader` has no intrinsic
/// width, and inside the desktop window's `NSHostingView` — which asks SwiftUI
/// for a fitting size rather than imposing one — that left the layout with no
/// fixed point to settle on, pinning the main thread. `scaleEffect` is a
/// render-time transform, so it needs no measurement and is safe in any host.
struct MeterBar: View {
    let value: Double
    let color: Color
    var height: CGFloat = 6

    private var fraction: Double { min(max(value, 0), 1) }

    var body: some View {
        Capsule()
            .fill(color.opacity(0.2))
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(color)
                    .scaleEffect(x: fraction, y: 1, anchor: .leading)
            }
            .frame(height: height)
            .accessibilityElement()
            .accessibilityValue(Text("\(Int(fraction * 100)) percent"))
    }
}
