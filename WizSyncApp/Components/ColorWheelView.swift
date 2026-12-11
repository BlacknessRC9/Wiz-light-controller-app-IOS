import SwiftUI

struct ColorWheelView: View {
    @Binding var selectedColor: RGBColor
    var onDragChanged: () -> Void
    var onDragEnded: () -> Void

    @State private var hue: Double = 0.55
    @State private var saturation: Double = 1.0

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let radius = size / 2.0
            let center = CGPoint(x: geo.size.width / 2.0, y: geo.size.height / 2.0)

            ZStack {
                Circle()
                    .fill(
                        AngularGradient(
                            gradient: Gradient(colors: (0...36).map {
                                Color(hue: Double($0) / 36.0, saturation: 1.0, brightness: 1.0)
                            }),
                            center: .center
                        )
                    )
                    .overlay(
                        RadialGradient(
                            gradient: Gradient(colors: [.white, .white.opacity(0)]),
                            center: .center,
                            startRadius: 0,
                            endRadius: radius
                        )
                    )
                    .clipShape(Circle())
                    .overlay(Circle().stroke(AppTheme.border, lineWidth: 2))

                let angle = hue * Double.pi * 2.0
                let indicatorX = center.x + CGFloat(cos(angle) * saturation) * radius
                let indicatorY = center.y + CGFloat(sin(angle) * saturation) * radius

                Circle()
                    .fill(selectedColor.swiftUIColor)
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.6), radius: 3)
                    .position(x: indicatorX, y: indicatorY)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = Double(value.location.x - center.x)
                        let dy = Double(value.location.y - center.y)
                        var angle = atan2(dy, dx)
                        if angle < 0 { angle += Double.pi * 2.0 }
                        hue = angle / (Double.pi * 2.0)
                        saturation = min(1.0, hypot(dx, dy) / Double(radius))
                        selectedColor = RGBColor.fromHSB(hue: hue, saturation: saturation, brightness: 1.0)
                        onDragChanged()
                    }
                    .onEnded { _ in
                        onDragEnded()
                    }
            )
            .onAppear {
                let hsb = selectedColor.toHSB()
                hue = hsb.h
                saturation = hsb.s
            }
            .onChange(of: selectedColor) { newColor in
                let hsb = newColor.toHSB()
                if abs(hsb.h - hue) > 0.02 || abs(hsb.s - saturation) > 0.02 {
                    hue = hsb.h
                    saturation = hsb.s
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
