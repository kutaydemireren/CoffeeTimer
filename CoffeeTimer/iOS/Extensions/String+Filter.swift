//
//  String+Filter.swift
//  CoffeeTimer
//
//  Created by Kutay Demireren on 06/05/2023.
//

import Foundation

extension String {
    /// Keeps what can be part of a typed number: digits, the first decimal point and a leading minus.
    /// A comma is read as a decimal point, so "12,5" is "12.5". Partial input such as "12." or "-" stays as typed.
    func filteringNonNumerics() -> String {
        let filtered = replacingOccurrences(of: ",", with: ".").filter { "0123456789.-".contains($0) }
        return (filtered.hasPrefix("-") ? "-" : "") + filtered.keepingDigits(andFirst: ".")
    }

    /// Keeps what can be part of a time typed as m:ss: digits and the first colon. A point is read as a colon, so "1.15" is "1:15".
    func filteringNonClock() -> String {
        replacingOccurrences(of: ".", with: ":").keepingDigits(andFirst: ":")
    }

    private func keepingDigits(andFirst separator: Character) -> String {
        var hasSeparator = false
        return filter { character in
            if character == separator, !hasSeparator {
                hasSeparator = true
                return true
            }
            return "0123456789".contains(character)
        }
    }
}
