//
//  ImmersiveView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 30/6/2026.
//

import SwiftUI
import RealityKit

// If you have an AppModel type with @Observable, we can accept it from the environment.
// Using a generic placeholder to avoid compile errors if AppModel isn't available at build time would hide issues,
// so we rely on the actual AppModel existing in the project as referenced by DigitalReplicaVisionApp.

struct ImmersiveView: View {
    @Environment(AppModel.self) private var appModel

    var body: some View {
        // A minimal RealityView that displays an empty scene is sufficient to satisfy the compiler
        RealityView { content in
            // Setup your RealityKit content here if needed
        }
        .gesture(TapGesture().targetedToAnyEntity().onEnded { _ in
            // Example interaction hook; keep empty to avoid changing behavior
        })
    }
}

#Preview("ImmersiveView Preview") {
    ImmersiveView()
        .environment(AppModel())
}
