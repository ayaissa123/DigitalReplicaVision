//
//  DeleteView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//

import SwiftUI

struct DeleteView: View {
    @EnvironmentObject var appState: AppState
    @State private var showConfirm = false
    @State private var deleteComplete = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                HeroBadge(
                    systemImage: deleteComplete ? "checkmark.shield.fill" : "trash.fill",
                    gradient: deleteComplete ? .brand : .brandDanger
                )
                .padding(.top, 40)

                Text(deleteComplete ? "Data Deleted" : "Delete All Data")
                    .font(.title.bold())

                Text(deleteComplete ? "All personal data has been permanently removed from this device." : "This permanently removes all uploaded files and AI results. Perform this step in the participant's presence."
                )
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 460)
                .cardStyle()

                if !deleteComplete {
                    Button(role: .destructive) {
                        showConfirm = true
                    } label: {
                        Label("Delete All Data", systemImage: "trash")
                    }
                    .buttonStyle(.dangerProminent)
                    .controlSize(.large)

                }

                Spacer()
            }
            .padding(36)
            .appBackground()
            .navigationTitle("Delete Data")
            .confirmationDialog("Delete all participant data?", isPresented: $showConfirm, titleVisibility: .visible) {
                Button("Delete Everything", role: .destructive) {
                    appState.resetAll()
                    deleteComplete = true
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                    Text("This cannot be undone.")
            }
        }
    }
}
