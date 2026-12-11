import SwiftUI

struct GradientEditorView: View {
    @Binding var gradient: GradientConfig
    @Binding var activeStopID: UUID?

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let sortedStops = gradient.stops.sorted { $0.position < $1.position }
                let swiftStops = sortedStops.map {
                    Gradient.Stop(color: $0.color.swiftUIColor, location: $0.position)
                }

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(stops: swiftStops.isEmpty ? [Gradient.Stop(color: .cyan, location: 0)] : swiftStops),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 36)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppTheme.border, lineWidth: 1))

                    ForEach(gradient.stops) { stop in
                        let isSelected = activeStopID == stop.id
                        Circle()
                            .fill(stop.color.swiftUIColor)
                            .frame(width: isSelected ? 26 : 22, height: isSelected ? 26 : 22)
                            .overlay(
                                Circle().stroke(isSelected ? Color.white : Color.black.opacity(0.8), lineWidth: isSelected ? 3 : 1.5)
                            )
                            .shadow(radius: 3)
                            .position(x: max(12, min(width - 12, CGFloat(stop.position) * width)), y: 18)
                            .onTapGesture {
                                activeStopID = stop.id
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        activeStopID = stop.id
                                        let newPos = min(1.0, max(0.0, Double(value.location.x / width)))
                                        if let idx = gradient.stops.firstIndex(where: { $0.id == stop.id }) {
                                            gradient.stops[idx].position = newPos
                                        }
                                    }
                            )
                    }
                }
            }
            .frame(height: 38)

            HStack(spacing: 10) {
                Button {
                    let pos = Double.random(in: 0.15...0.85)
                    let sampled = GradientEngine.sampleGradient(stops: gradient.stops, at: pos, wrap: false)
                    let newStop = GradientStop(position: pos, color: sampled)
                    gradient.stops.append(newStop)
                    activeStopID = newStop.id
                } label: {
                    Label("Add Stop", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.accent)

                Button(role: .destructive) {
                    guard gradient.stops.count > 2, let id = activeStopID else { return }
                    gradient.stops.removeAll { $0.id == id }
                    activeStopID = gradient.stops.first?.id
                } label: {
                    Label("Remove", systemImage: "trash")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .disabled(gradient.stops.count <= 2 || activeStopID == nil)

                Spacer()

                Menu("Palettes") {
                    ForEach(GradientConfig.namedPalettes, id: \.name) { item in
                        Button(item.name) {
                            gradient.stops = item.stops
                            activeStopID = gradient.stops.first?.id
                        }
                    }
                }
                .font(.caption.bold())
            }
        }
        .onAppear {
            if activeStopID == nil {
                activeStopID = gradient.stops.first?.id
            }
        }
    }
}
