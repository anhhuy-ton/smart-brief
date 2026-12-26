//
//  LibraryRow.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

struct LibraryRow: View {
    let brief: Brief
    let onTap: () -> Void

    var body: some View {
        MSListRow(
            "\(brief.title)",
            subtitle: subtitle,
            systemImage: brief.source.systemImage,
            tileColor: brief.source.tileColor,
            accessory: .disclosure,
            action: onTap
        )
    }

    private var subtitle: LocalizedStringKey {
        "\(brief.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(brief.status.title)"
    }
}
