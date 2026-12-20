import SwiftUI

@main
struct CrashLensApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .tint(Palette.accent)
                .preferredColorScheme(colorScheme)
        }
    }

    private var colorScheme: ColorScheme? {
        switch model.settings.theme {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }
}
