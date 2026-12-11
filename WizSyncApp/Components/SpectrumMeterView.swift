import SwiftUI

struct SpectrumMeterView: View {
    let telemetry: AudioTelemetry

    private var bands: [(String, Double, Color)] {
        [
            ("SUB", telemetry.subBass, .purple),
            ("BASS", telemetry.bass, .pink),
            ("MIDS", telemetry.mids, .cyan),
            ("HIGH", telemetry.highs, .mint)
        ]
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(bands, id: \.0) { label, value, color in
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.08))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(
                                    LinearGradient(
                                        colors: [color.opacity(0.6), color],
                                        startPoint: .bottom,
                                        endPoint: .top
                                    )
                                )
                                .frame(height: max(4, geo.size.height * CGFloat(min(1.0, max(0.0, value)))))
                                .animation(.linear(duration: 0.06), value: value)
                        }
                    }
                    .frame(height: 68)

                    Text(label)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                }
            }

            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 44, height: 44)
                    Circle()
                        .fill(Color.orange.opacity(0.2 + telemetry.beatIntensity * 0.8))
                        .frame(width: 24 + CGFloat(telemetry.beatIntensity) * 18, height: 24 + CGFloat(telemetry.beatIntensity) * 18)
                        .shadow(color: .orange.opacity(telemetry.beatIntensity), radius: 8)
                }
                .frame(height: 68)

                Text("BEAT")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(telemetry.beatIntensity > 0.4 ? .orange : AppTheme.textSecondary)
            }
        }
        .padding(12)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }
}
