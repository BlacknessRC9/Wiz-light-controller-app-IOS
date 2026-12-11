import SwiftUI

struct PresetsTabView: View {
    @EnvironmentObject var vm: AppViewModel
    @State private var newPresetName = ""
    @State private var selectedCategory: PresetCategory? = nil
    @State private var targetDeviceID: UUID? = nil

    private var filteredPresets: [LightPreset] {
        guard let cat = selectedCategory else { return vm.presets }
        return vm.presets.filter { $0.category == cat }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("SAVE CURRENT GRADIENT & AUDIO PROFILE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)

                    HStack(spacing: 8) {
                        TextField("Preset Name (e.g. Late Night Synth)", text: $newPresetName)
                            .textFieldStyle(.roundedBorder)
                        Button("Save") {
                            vm.saveCurrentAsPreset(name: newPresetName)
                            newPresetName = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .disabled(newPresetName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

                if !vm.devices.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("APPLY PRESET TO")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                        LightTargetPickerBar(selectedDeviceID: $targetDeviceID)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(title: "All (\(vm.presets.count))", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(PresetCategory.allCases) { cat in
                            let count = vm.presets.filter { $0.category == cat }.count
                            categoryChip(title: "\(cat.rawValue) (\(count))", isSelected: selectedCategory == cat) {
                                selectedCategory = cat
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("PRESETS (\(filteredPresets.count))")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                        Spacer()
                        Button("Restore Built-in") {
                            vm.restoreBuiltInPresets()
                        }
                        .font(.caption2.bold())
                        .foregroundColor(AppTheme.accent)
                    }

                    ForEach(filteredPresets) { preset in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(preset.name)
                                            .font(.subheadline.bold())
                                        Text(preset.category.rawValue.uppercased())
                                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(categoryColor(preset.category).opacity(0.2))
                                            .foregroundColor(categoryColor(preset.category))
                                            .cornerRadius(4)
                                    }
                                    Text("\(preset.audioConfig.effect.rawValue) • \(preset.audioConfig.frequencyTarget.shortName) • \(preset.gradient.animationMode.rawValue)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(AppTheme.textSecondary)
                                }
                                Spacer()
                                Button("Apply") {
                                    vm.applyPreset(preset, targetDeviceID: targetDeviceID)
                                }
                                .font(.caption.bold())
                                .buttonStyle(.borderedProminent)
                                .tint(AppTheme.accent)

                                Button(role: .destructive) {
                                    vm.deletePreset(preset)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                            }

                            StripSegmentBarView(
                                colors: preset.zoneColors,
                                selectedZones: [],
                                interactive: false,
                                gammaPreview: false
                            )
                        }
                        .padding(12)
                        .background(Color.white.opacity(0.04))
                        .cornerRadius(10)
                    }
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
            }
            .padding(14)
        }
        .background(AppTheme.bg)
    }

    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(isSelected ? AppTheme.accent.opacity(0.22) : AppTheme.card)
                .foregroundColor(isSelected ? AppTheme.accent : AppTheme.textPrimary)
                .cornerRadius(18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(isSelected ? AppTheme.accent : AppTheme.border, lineWidth: 1)
                )
        }
    }

    private func categoryColor(_ cat: PresetCategory) -> Color {
        switch cat {
        case .rainbow: return .pink
        case .neon: return .cyan
        case .party: return .orange
        case .chill: return .mint
        case .custom: return .purple
        }
    }
}
