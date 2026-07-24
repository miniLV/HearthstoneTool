//
//  HearthstoneToolTests.swift
//  HearthstoneToolTests
//
//  Created by tyrion.liang on 2025/8/23.
//

import Testing
@testable import HearthstoneTool

struct HearthstoneToolTests {

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
    }

    @Test func panelFloatingPreferenceUsesStandardWindowLevels() {
        #expect(HearthstonePanel.level(isFloating: true) == .floating)
        #expect(HearthstonePanel.level(isFloating: false) == .normal)
    }

}
