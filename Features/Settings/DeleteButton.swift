//
//  DeleteButton.swift
//  SmartBrief
//

import SwiftUI

/// A list row that asks before it deletes.
struct DeleteButton: View {
    @State private var isConfirming = false
    let title: LocalizedStringKey
    let question: LocalizedStringKey
    let consequence: LocalizedStringKey
    let isDisabled: Bool
    let onDelete: () -> Void

    var body: some View {
        Button(title, role: .destructive) { isConfirming = true }
            .disabled(isDisabled)
            .confirmationDialog(question, isPresented: $isConfirming, titleVisibility: .visible) {
                Button(title, role: .destructive, action: onDelete)
            } message: {
                Text(consequence)
            }
    }
}
