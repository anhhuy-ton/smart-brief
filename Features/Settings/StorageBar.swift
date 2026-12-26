//
//  StorageBar.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

/// What takes up the space, as one bar. Colors match the tiles of the rows below it.
struct StorageBar: View {
    @Environment(\.adTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let usage: StorageUsage

    private static let height: CGFloat = 16
    private static let gap: CGFloat = 2

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.small) {
            GeometryReader { geometry in
                let widths = Self.widths(for: parts.map(\.bytes), in: geometry.size.width, gap: Self.gap, minimum: 8)
                HStack(spacing: Self.gap) {
                    ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                        part.color.frame(width: widths[index])
                    }
                }
            }
            .frame(height: Self.height)
            .clipShape(.capsule)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: theme.spacing.medium) { legend }
                VStack(alignment: .leading, spacing: theme.spacing.small) { legend }
            }
        }
        .animation(reduceMotion ? nil : .smooth, value: usage)
        // The rows below say the same with exact numbers.
        .accessibilityHidden(true)
    }

    private var legend: some View {
        ForEach(parts) { part in
            HStack(spacing: 6) {
                Circle().fill(part.color).frame(width: 9, height: 9)
                Text(part.name)
                    .font(.footnote)
                    .adForeground(\.secondaryLabel)
                    .lineLimit(1)
            }
        }
    }

    private var parts: [Part] {
        [
            Part(id: "audio", name: "Audio", bytes: usage.audio + usage.unfinishedRecordings, color: ADIconTileColor.pink.color),
            Part(id: "models", name: "Speech model", bytes: usage.models, color: ADIconTileColor.blue.color),
            Part(id: "temporary", name: "Temporary", bytes: usage.temporary, color: ADIconTileColor.orange.color)
        ].filter { $0.bytes > 0 }
    }

    private struct Part: Identifiable {
        let id: String
        let name: LocalizedStringKey
        let bytes: Int64
        let color: Color
    }

    /// Splits the width by size, but keeps small parts wide enough to see.
    nonisolated static func widths(for sizes: [Int64], in width: CGFloat, gap: CGFloat, minimum: CGFloat) -> [CGFloat] {
        guard !sizes.isEmpty else { return [] }
        let available = max(width - gap * CGFloat(sizes.count - 1), 0)
        guard available > minimum * CGFloat(sizes.count) else {
            return sizes.map { _ in available / CGFloat(sizes.count) }
        }
        var small: Set<Int> = []
        while true {
            let rest = available - minimum * CGFloat(small.count)
            let total = sizes.indices.filter { !small.contains($0) }.reduce(0.0) { $0 + Double(sizes[$1]) }
            func share(_ index: Int) -> CGFloat { rest * CGFloat(Double(sizes[index]) / total) }
            let tooSmall = sizes.indices.filter { !small.contains($0) && share($0) < minimum }
            if tooSmall.isEmpty {
                return sizes.indices.map { small.contains($0) ? minimum : share($0) }
            }
            small.formUnion(tooSmall)
        }
    }
}
