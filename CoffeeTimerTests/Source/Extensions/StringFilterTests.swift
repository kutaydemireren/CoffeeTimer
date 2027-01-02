//
//  StringFilterTests.swift
//  CoffeeTimerTests
//
//  Created by Kutay Demireren on 01/01/2027.
//

import XCTest
@testable import CoffeeTimer

final class StringFilterTests: XCTestCase {
    func test_filteringNonNumerics_whenHasLetters_shouldKeepOnlyTheNumber() {
        XCTAssertEqual("250.0Weekend Guests".filteringNonNumerics(), "250.0")
        XCTAssertEqual("2a5b0".filteringNonNumerics(), "250")
        XCTAssertEqual("12.a".filteringNonNumerics(), "12.")
        XCTAssertEqual("abc".filteringNonNumerics(), "")
    }

    func test_filteringNonNumerics_whenLettersReadAsDouble_shouldRemoveThem() {
        XCTAssertEqual("nan".filteringNonNumerics(), "")
        XCTAssertEqual("inf".filteringNonNumerics(), "")
        XCTAssertEqual("1e5".filteringNonNumerics(), "15")
        XCTAssertEqual("0x1F".filteringNonNumerics(), "01")
    }

    func test_filteringNonNumerics_whenPartialInput_shouldKeepItAsTyped() {
        for text in ["", "-", "-5", "12", "12.", "12.5", "250.0"] {
            XCTAssertEqual(text.filteringNonNumerics(), text)
        }
    }

    func test_filteringNonNumerics_whenSymbolsAreMisplaced_shouldRemoveThem() {
        XCTAssertEqual("250.0.".filteringNonNumerics(), "250.0")
        XCTAssertEqual("250-".filteringNonNumerics(), "250")
        XCTAssertEqual("--5".filteringNonNumerics(), "-5")
    }

    func test_filteringNonNumerics_whenHasComma_shouldReadItAsDecimalPoint() {
        XCTAssertEqual("12,5".filteringNonNumerics(), "12.5")
        XCTAssertEqual("12,".filteringNonNumerics(), "12.")
        XCTAssertEqual(",5".filteringNonNumerics(), ".5")
    }

    func test_filteringNonNumerics_whenHasMoreThanOneSeparator_shouldKeepTheFirst() {
        XCTAssertEqual("12,5,".filteringNonNumerics(), "12.5")
        XCTAssertEqual("12.5,".filteringNonNumerics(), "12.5")
        XCTAssertEqual("1,250.5".filteringNonNumerics(), "1.2505")
    }

    func test_filteringNonClock_whenHasLetters_shouldKeepDigitsAndColon() {
        XCTAssertEqual("1:15abc".filteringNonClock(), "1:15")
        XCTAssertEqual("a1b:c1d5".filteringNonClock(), "1:15")
        XCTAssertEqual("abc".filteringNonClock(), "")
    }

    func test_filteringNonClock_whenPartialInput_shouldKeepItAsTyped() {
        for text in ["", ":", "1", "1:", "1:1", "1:15", "75"] {
            XCTAssertEqual(text.filteringNonClock(), text)
        }
    }

    func test_filteringNonClock_whenHasMoreThanOneColon_shouldKeepTheFirst() {
        XCTAssertEqual("1:15:".filteringNonClock(), "1:15")
    }

    func test_filteringNonClock_whenHasPoint_shouldReadItAsColon() {
        XCTAssertEqual("1.15".filteringNonClock(), "1:15")
        XCTAssertEqual("1.".filteringNonClock(), "1:")
        XCTAssertEqual("1:15.".filteringNonClock(), "1:15")
    }
}
