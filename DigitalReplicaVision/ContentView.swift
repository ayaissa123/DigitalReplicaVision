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
                set: { isPresented in if !isPresented { appState.errorMessage = nil } }
            )
        ) {
            Button("OK") { appState.errorMessage = nil }
        } message: {
            Text(appState.errorMessage ?? "")
        }
    }
}
