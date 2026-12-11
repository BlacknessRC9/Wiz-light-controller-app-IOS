import SwiftUI

struct StripSegmentBarView: View {
    let colors: [RGBColor]
    let selectedZones: Set<Int>
    var lockedOffZones: Set<Int> = []
    let interactive: Bool
    let gammaPreview: Bool
    var onTapZone: ((Int) -> Void)? = nil

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<12, id: \.self) { idx in
                let col = idx < colors.count ? colors[idx] : .black
                let isSelected = selectedZones.contains(idx)
                let isLockedOff = lockedOffZones.contains(idx)
                let isOff = col.isOff || isLockedOff

                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isOff ? Color(red: 0.03, green: 0.03, blue: 0.04) : col.previewSwiftUIColor(gammaActive: gammaPreview))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(
                                    interactive && isSelected
                                        ? Color.white
                                        : (isLockedOff ? Color.red.opacity(0.6) : AppTheme.border),
                                    lineWidth: interactive && isSelected ? 2.5 : 1
                                )
                        )

                    if interactive {
                        VStack(spacing: 1) {
                            Text("\(idx + 1)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(isOff ? .gray : (luminance(of: col) > 0.5 ? .black : .white.opacity(0.95)))
                            if isLockedOff {
                                Text("OFF")
                                    .font(.system(size: 7, weight: .black, design: .monospaced))
                                    .foregroundColor(.red)
                            }
                        }
                    } else if isLockedOff {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.red.opacity(0.75))
                    }
                }
                .frame(height: interactive ? 48 : 20)
                .onTapGesture {
                    if interactive {
                        onTapZone?(idx)
                    }
                }
            }
        }
    }

    private func luminance(of c: RGBColor) -> Double {
        (0.299 * Double(c.r) + 0.587 * Double(c.g) + 0.114 * Double(c.b)) / 255.0
    }
}
