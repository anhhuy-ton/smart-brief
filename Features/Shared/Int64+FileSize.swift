//
//  Int64+FileSize.swift
//  SmartBrief
//

import Foundation

extension Int64 {
    /// "1.5 GB"
    var fileSize: String { formatted(.byteCount(style: .file)) }
}
