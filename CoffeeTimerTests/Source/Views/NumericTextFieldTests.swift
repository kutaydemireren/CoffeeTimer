//
//  NumericTextFieldTests.swift
//  CoffeeTimerTests
//
//  Created by Kutay Demireren on 02/01/2027.
//

import XCTest
@testable import CoffeeTimer

final class NumericTextFieldTests: XCTestCase {
    private let range = NumericTextField.Range(minimum: 1, maximum: 1000)

    func test_readNumber_whenInRange_shouldKeepTextAndValue() {
        assertReadNumber(from: "12.5", text: "12.5", value: 12.5)
        assertReadNumber(from: "1000", text: "1000", value: 1000)
    }

    func test_readNumber_whenHasComma_shouldReadItAsDecimalPoint() {
        assertReadNumber(from: "12,5", text: "12.5", value: 12.5)
    }

    func test_readNumber_whenEmpty_shouldBeMissing() {
        assertReadNumber(from: "", text: "", value: 0)
        assertReadNumber(from: "abc", text: "", value: 0)
    }

    func test_readNumber_whenOutOfRange_shouldClearTextAndValue() {
        assertReadNumber(from: "1001", text: "", value: 0)
        assertReadNumber(from: "0", text: "", value: 0)
        assertReadNumber(from: "-5", text: "", value: 0)
    }

    func test_readNumber_whenPartialInput_shouldKeepItAsTyped() {
        assertReadNumber(from: "12.", text: "12.", value: 12)
        assertReadNumber(from: "-", text: "-", value: 0)
        assertReadNumber(from: ".", text: ".", value: 0)
    }

    func test_readNumber_whenZeroIsInRange_shouldKeepIt() {
        let range = NumericTextField.Range(minimum: 0, maximum: 1000)

        assertReadNumber(from: "0", in: range, text: "0", value: 0)
        assertReadNumber(from: "0.5", in: range, text: "0.5", value: 0.5)
    }

    private func assertReadNumber(
        from typedText: String,
        in range: NumericTextField.Range? = nil,
        text: String,
        value: Double,
        line: UInt = #line
    ) {
        let number = NumericTextField.readNumber(from: typedText, in: range ?? self.range)
        XCTAssertEqual(number.text, text, line: line)
        XCTAssertEqual(number.value, value, line: line)
    }
}
