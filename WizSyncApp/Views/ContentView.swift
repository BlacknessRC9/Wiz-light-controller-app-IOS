import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("WIZ // SYNC")
                                .font(.system(size: 16, weight: .black, design: .monospaced))
                                .foregroundColor(AppTheme.textPrimary)
                            if vm.telemetry.isBroadcasting {
                                Text("LIVE AUDIO \(Int(vm.telemetry.fps))FPS")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.red.opacity(0.25))
                                    .foregroundColor(.red)
                                    .cornerRadius(4)
                            } else if vm.isGradientAnimating {
                                Text(vm.keepAliveInBackground ? "BG GRADIENT" : "ANIMATING")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(AppTheme.accent.opacity(0.22))
                                    .foregroundColor(AppTheme.accent)
                                    .cornerRadius(4)
                            }
                        }
                        Text(vm.statusMessage)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            vm.setAllPower(on: true)
                        } label: {
                            Text("ALL ON")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Color.green.opacity(0.2))
                                .foregroundColor(.green)
                                .cornerRadius(6)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.green.opacity(0.4), lineWidth: 1))
                        }

                        Button {
                            vm.setAllPower(on: false)
                        } label: {
                            Text("ALL OFF")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Color.red.opacity(0.2))
                                .foregroundColor(.red)
                                .cornerRadius(6)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.red.opacity(0.4), lineWidth: 1))
                        }
                    }
                }

                StripSegmentBarView(
                    colors: vm.livePreviewColors,
                    selectedZones: [],
                    lockedOffZones: vm.globalDisabledZones,
                    interactive: false,
                    gammaPreview: vm.perceptualGamma
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(AppTheme.card)
            .overlay(Rectangle().frame(height: 1).foregroundColor(AppTheme.border), alignment: .bottom)

            TabView {
                LightsTabView()
                    .tabItem {
                        Label("Lights", systemImage: "light.strip.2")
                    }

                ColorSegmentsTabView()
                    .tabItem {
                        Label("Color & LED", systemImage: "paintpalette.fill")
                    }

                AudioSyncTabView()
                    .tabItem {
                        Label("Audio Sync", systemImage: "waveform.circle.fill")
                    }

                PresetsTabView()
                    .tabItem {
                        Label("Presets", systemImage: "sparkles.rectangle.stack")
                    }
            }
            .tint(AppTheme.accent)
        }
        .background(AppTheme.bg.ignoresSafeArea())
    }
}
