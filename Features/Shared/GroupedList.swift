//
//  GroupedList.swift
//  SmartBrief
//
//  An inset grouped List in the theme's colors. A plain List always draws the system's own.
//

import AtlasDesign
import SwiftUI

struct GroupedList<Content: View>: View {
    @Environment(\.adColors) private var colors
    @ViewBuilder let content: Content

    var body: some View {
        List {
            Group { content }
                .listRowBackground(colors.secondaryGroupedBackground)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .adBackground(\.groupedBackground)
    }
}
