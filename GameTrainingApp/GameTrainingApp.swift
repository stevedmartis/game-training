import SwiftUI
import GameTrainingCore

/// Punto de entrada para la aplicación Game Training en iOS
@main
public struct GameTrainingApp: App {
    public init() {
        NotificationSchedulerService.shared.configure()
    }
    
    public var body: some Scene {
        WindowGroup {
            AppRootView()
                .preferredColorScheme(.dark)
        }
    }
}
