import SwiftUI

@main
struct ICloudMusicPlayerApp: App {
    @StateObject private var player = AudioPlayerModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
        }
    }
}
