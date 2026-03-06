//
//  VoxUITests.swift
//  VoxUITests
//
//  Created by Bhaveek Jain on 04/03/26.
//

import XCTest

final class VoxUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDashboardOpensOnLaunch() throws {
        let app = XCUIApplication()
        app.launchEnvironment["VOX_UI_TEST_MODE"] = "1"
        app.launch()

        XCTAssertTrue(app.staticTexts["dashboard.overview.title"].waitForExistence(timeout: 5))
    }
}
