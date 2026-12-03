//
//  Copyright © 2026 Alexandre Reol
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program. If not, see <https://www.gnu.org/licenses/>.
//

import Foundation

/// Represents the price of a meal.
class Price: Identifiable {
    /// The unique identifier of the price.
    var id: UUID
    /// The price for students.
    let student: Double?
    /// The price for staff.
    let staff: Double?
    /// The price for external customers.
    let extern: Double?
    /// The currency string.
    private let currencyString = " CHF"

    init(
        student: Double? = nil,
        staff: Double? = nil,
        extern: Double? = nil
    ) {
        self.id = UUID()
        self.student = student
        self.staff = staff
        self.extern = extern
    }

    /// Creates a price only if at least one of the given prices is above 0.
    ///
    /// Some menus come with no prices or prices of 0 (for example closed lines), and such a dish shows no price.
    static func ifAny(
        student: Double?,
        staff: Double?,
        extern: Double?
    ) -> Price? {
        let hasPrice = [student, staff, extern].contains { ($0 ?? 0) > 0 }
        return hasPrice ? Price(student: student, staff: staff, extern: extern) : nil
    }

    /// Returns the price as a string according to user settings,
    /// or `nil` if there is no price to show.
    func getString() -> String? {
        // A missing price or a price of 0 means there is no price for that group
        let student = student.flatMap { $0 > 0 ? $0 : nil }
        let staff = staff.flatMap { $0 > 0 ? $0 : nil }
        let extern = extern.flatMap { $0 > 0 ? $0 : nil }
        guard student != nil || staff != nil || extern != nil else {
            return nil
        }
        let fullString = [student, staff, extern]
            .map { $0?.toCHFstring() ?? "–" }
            .joined(separator: "/") + currencyString
#if !APPCLIP
        let price: Double?
        switch SettingsManager.shared.priceType {
        case .all: return fullString
        case .student: price = student ?? staff ?? extern
        case .staff: price = staff ?? extern
        case .external: price = extern
        }
        return price.map { $0.toCHFstring() + currencyString }
#else
        return fullString
#endif
    }
}

extension Price {
    /// An example price for testing purposes.
    static let example = Price(
        student: 6.00,
        staff: 9.00,
        extern: 12.00
    )
}
