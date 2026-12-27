//
//  LicensesView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct LicensesView: View {
    let onSelect: (SoftwareLicense) -> Void

    var body: some View {
        List {
            Section {
                ForEach(SoftwareLicense.allCases) { license in
                    ADListRow(
                        "\(license.name)",
                        subtitle: "\(license.owner) · \(license.kind)",
                        accessory: .disclosure
                    ) { onSelect(license) }
                }
            } footer: {
                Text("SmartBrief is built with the work of these open source projects.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Licenses")
    }
}
