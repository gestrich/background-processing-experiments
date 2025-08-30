import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            BackgroundFetchView()
                .tabItem {
                    Label("App Refresh", systemImage: "arrow.clockwise")
                }
            
            BackgroundProcessingView()
                .tabItem {
                    Label("Processing", systemImage: "gearshape.2")
                }
            
            BackgroundDownloadsView()
                .tabItem {
                    Label("Downloads", systemImage: "arrow.down.circle")
                }
            
            BackgroundAudioView()
                .tabItem {
                    Label("Audio", systemImage: "speaker.wave.2")
                }
        }
    }
}