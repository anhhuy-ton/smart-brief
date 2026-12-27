//
//  SoftwareLicenseTests.swift
//  SmartBriefTests
//

import Testing
@testable import SmartBrief

struct SoftwareLicenseTests {
    @Test(arguments: SoftwareLicense.allCases)
    func everyLicenseComesWithItsFullText(license: SoftwareLicense) throws {
        let text = try #require(license.text)
        #expect(text.contains("Copyright"))
        #expect(text.contains(license.kind == "MIT" ? "Permission is hereby granted" : "END OF TERMS AND CONDITIONS"))
        #expect(license.website != nil)
    }
}
