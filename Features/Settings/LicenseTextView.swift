//
//  LicenseTextView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct LicenseTextView: View {
    @Environment(\.adTheme) private var theme
    let license: SoftwareLicense

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.large) {
                VStack(alignment: .leading, spacing: theme.spacing.small) {
                    ADText(verbatim: license.purpose)
                    if let website = license.website {
                        Link("Open the project page", destination: website)
                            .font(.subheadline)
                    }
                }
                ADText(verbatim: license.text ?? "", style: .footnote, color: \.secondaryLabel)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .adBackground(\.background)
        .navigationTitle(license.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
