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
            VStack(spacing: 22) {
                Image(systemName: deleteComplete ? "checkmark.seal.fill" : "trash.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(deleteComplete ? .fieldMoss : .fieldRust)
                    .padding(.top, 44)

                Text(deleteComplete ? "Data deleted" : "Delete all data")
                    .font(.fieldDisplay(28))
                    .foregroundStyle(.fieldInk)

                Text(deleteComplete ? "All personal data has been permanently removed from this device." : "This permanently removes all uploaded files and AI results. Perform this step in the participant's presence."
                )
                .font(.system(size: 14))
                .multilineTextAlignment(.center)
                .foregroundStyle(.fieldInkMuted)
                .frame(maxWidth: 420)

                if !deleteComplete {
                    Button(role: .destructive) {
                        showConfirm = true
                    } label: {
                        Label("Delete all data", systemImage: "trash")
                    }
                    .buttonStyle(.fieldDanger)

                }

                Spacer()
            }
            .padding(36)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .fieldBackground()
            .navigationTitle("Delete Data")
            .confirmationDialog("Delete all participant data?", isPresented: $showConfirm, titleVisibility: .visible) {
                Button("Delete Everything", role: .destructive) {
                    appState.resetAll()
                    deleteComplete = true
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        deleteComplete = false
                        appState.activeTab = .home
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                    Text("This cannot be undone.")
            }
        }
    }
}
