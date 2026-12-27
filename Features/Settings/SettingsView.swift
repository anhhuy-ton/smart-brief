//
//  SettingsView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct SettingsView: View {
    @ObservedObject var storage: StorageViewModel
    let onShowStorage: () -> Void
    let onShowLicenses: () -> Void

    var body: some View {
        List {
            Section {
                ADListRow(
                    "Storage",
                    subtitle: storage.usage.map { "\($0.total.fileSize)" },
                    systemImage: "internaldrive.fill",
                    tileColor: .indigo,
                    accessory: .disclosure,
                    action: onShowStorage
                )
            }
            Section {
                ADListRow(
                    "Private by design",
                    subtitle: "Your audio stays on this iPhone.",
                    systemImage: "lock.fill",
                    tileColor: .green
                )
                ADListRow(
                    "Licenses",
                    subtitle: "Open source software in SmartBrief",
                    systemImage: "doc.text.fill",
                    tileColor: .gray,
                    accessory: .disclosure,
                    action: onShowLicenses
                )
                ADListRow("Version", accessory: .value("\(Self.version)"))
            } header: {
                Text("About")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
        .task { await storage.measure() }
    }

    private static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }
}
