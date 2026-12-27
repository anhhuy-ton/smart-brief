//
//  SpeechModel+Display.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

extension SpeechModel {
    var statusTitle: LocalizedStringKey {
        switch state {
        case .active: "In use"
        case .notDownloaded: "Not downloaded"
        case .incomplete: "Download not finished"
        case .unused: "Not in use"
        }
    }

    var explanation: LocalizedStringKey {
        switch state {
        case .active: "Makes your transcripts and the live text while you record."
        case .notDownloaded: "SmartBrief downloads it before the next transcript."
        case .incomplete: "The download goes on with the next transcript."
        case .unused: "SmartBrief does not use this model. You can delete it safely."
        }
    }

    var tileColor: ADIconTileColor {
        switch state {
        case .active: .green
        case .notDownloaded, .incomplete: .orange
        case .unused: .gray
        }
    }
}
