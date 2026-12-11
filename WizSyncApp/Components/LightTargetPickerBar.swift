import SwiftUI

struct LightTargetPickerBar: View {
    @EnvironmentObject var vm: AppViewModel
    @Binding var selectedDeviceID: UUID?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                targetPill(
                    title: "All Lights",
                    icon: "sparkles",
                    isSelected: selectedDeviceID == nil,
                    isOn: vm.devices.contains(where: { $0.isOn }),
                    isCustom: false
                ) {
                    selectedDeviceID = nil
                }

                ForEach(vm.devices) { dev in
                    targetPill(
                        title: dev.name,
                        icon: dev.type.isStrip ? "light.strip.2" : "lightbulb.fill",
                        isSelected: selectedDeviceID == dev.id,
                        isOn: dev.isOn,
                        isCustom: dev.isCustomOverride
                    ) {
                        selectedDeviceID = dev.id
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func targetPill(
        title: String,
        icon: String,
        isSelected: Bool,
        isOn: Bool,
        isCustom: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isOn ? Color.green : Color.red.opacity(0.7))
                    .frame(width: 7, height: 7)
                Image(systemName: icon)
                    .font(.caption2)
                Text(title)
                    .font(.caption.bold())
                    .lineLimit(1)
                if isCustom {
                    Text("CUSTOM")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.orange.opacity(0.25))
                        .foregroundColor(.orange)
                        .cornerRadius(3)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? AppTheme.accent.opacity(0.22) : AppTheme.card)
            .foregroundColor(isSelected ? AppTheme.accent : AppTheme.textPrimary)
            .cornerRadius(20)
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(isSelected ? AppTheme.accent : AppTheme.border, lineWidth: 1)
            )
        }
    }
}
