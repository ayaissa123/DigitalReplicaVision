import SwiftUI
import Observation

// Represents the open/closed state of the ImmersiveSpace
enum ImmersiveSpaceState {
    case closed
    case open
}

// Observable application model shared through the environment
@Observable
final class AppModel {
    // The identifier for the ImmersiveSpace used in the app
    let immersiveSpaceID: String = "ImmersiveSpace"

    // Tracks whether the immersive space is currently open or closed
    var immersiveSpaceState: ImmersiveSpaceState = .closed
}
