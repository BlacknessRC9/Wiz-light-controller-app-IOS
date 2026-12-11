import SwiftUI

extension RGBColor {
    var swiftUIColor: Color {
        Color(
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0
        )
    }

    func previewSwiftUIColor(gammaActive: Bool) -> Color {
        if isOff { return Color(red: 0.03, green: 0.03, blue: 0.04) }
        guard gammaActive else { return swiftUIColor }
        func inv(_ v: Int) -> Double {
            pow(max(0.0, Double(v) / 255.0), 1.0 / 2.2)
        }
        return Color(red: inv(r), green: inv(g), blue: inv(b))
    }
}

enum AppTheme {
    static let bg = Color(red: 0.04, green: 0.04, blue: 0.05)
    static let card = Color(red: 0.08, green: 0.08, blue: 0.10)
    static let border = Color(red: 0.18, green: 0.18, blue: 0.22)
    static let accent = Color(red: 0.0, green: 0.85, blue: 1.0)
    static let textPrimary = Color(red: 0.94, green: 0.94, blue: 0.96)
    static let textSecondary = Color(red: 0.58, green: 0.58, blue: 0.64)
}

@main
struct WizSyncApp: App {
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .preferredColorScheme(.dark)
        }
    }
}
