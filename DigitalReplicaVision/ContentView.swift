import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house") }
            UploadView()
                .tabItem { Label("Upload", systemImage: "arrow.up.doc") }
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.text.rectangle") }
            ScenariosMenuView()
                .tabItem { Label("Experience", systemImage: "visionpro") }
            DeleteView()
                .tabItem { Label("Delete", systemImage: "trash") }
        }
    }
}
