//
//  VoxUITests.swift
//  VoxUITests
//
//  Created by Bhaveek Jain on 04/03/26.
//

import XCTest

// NOTE: Vox is a menu-bar app (NSApp.activationPolicy = .accessory) which
// cannot be reliably terminated by XCTest between measure iterations.
// XCTApplicationLaunchMetric requires terminate/relaunch cycles that are
// incompatible with accessory-mode apps.  Standard UI interaction tests
// are also impractical because the UI lives inside a MenuBarExtra popover.
//
// Meaningful test coverage lives in VoxTests (unit tests for Coordinator,
// TextProcessor, etc.).

final class VoxUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }
}
