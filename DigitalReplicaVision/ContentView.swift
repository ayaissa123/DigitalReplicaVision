import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        TabView(selection: $appState.activeTab) {
            HomeView()
                .tabItem { Label("Home", systemImage: "house") }
                .tag(AppTab.home)
            UploadView()
                .tabItem { Label("Upload", systemImage: "arrow.up.doc") }
                .tag(AppTab.upload)
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.text.rectangle") }
                .tag(AppTab.profile)
            ScenariosMenuView()
                .tabItem { Label("Experience", systemImage: "visionpro") }
                .tag(AppTab.scenarios)
            DeleteView()
                .tabItem { Label("Delete", systemImage: "trash") }
                .tag(AppTab.delete)
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { appState.errorMessage != nil },
                // Cleared on the next turn of the main loop, not while SwiftUI is updating the view.
                set: { isPresented in if !isPresented { DispatchQueue.main.async { appState.errorMessage = nil } } }
            )
        ) {
            Button("OK") { appState.errorMessage = nil }
        } message: {
            Text(appState.errorMessage ?? "")
        }
    }
}
