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

import CoreTransferable
import Foundation

/// Represent a single meal
class Meal: Identifiable {
    /// The unique identifier of the meal
    let id: UUID
    /// The title of the meal
    var title: String?
    /// The name of the meal
    var name: String?
    /// The description of the meal
    var description: String?
    /// The image URL of the meal
    let imageURL: URL?
    /// The price of the meal
    let price: Price?
    /// The meal types of the meal
    let mealType: [MealType]?
    /// The meat types of the meal
    let meatType: [MeatType]?
    /// The allergens of the meal
    let allergen: [Allergen]?

    init(
        title: String? = nil,
        name: String? = nil,
        description: String? = nil,
        imageURL: URL? = nil,
        price: Price? = nil,
        mealType: [MealType]? = nil,
        meatType: [MeatType]? = nil,
        allergen: [Allergen]? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.name = name
        self.description = description
        self.imageURL = imageURL
        self.price = price
        self.mealType = {
            // Remove "vegetarian" if "vegan" is present
            if var mealType,
               mealType.contains(.vegan),
               mealType.contains(.vegetarian) {
                mealType.removeAll { $0 == .vegetarian}
                return mealType
            } else {
                return mealType
            }
        }()
        self.meatType = meatType
        self.allergen = allergen
    }
}

extension Meal {
    /// The title as shown on the dish row, "Menu" if the meal has none.
    /// All-caps titles ("GARDEN") are capitalized to "Garden"; others keep the API's casing apart from a capital
    /// first letter, so units stay as sent ("Hot & Cold 100g", not "100G")
    var displayTitle: String {
        guard let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            return .init(localized: "MENU")
        }
        guard title.contains(where: \.isLowercase) else {
            return title.capitalized
        }
        // API text, not the device language: no locale-specific casing (e.g. a Turkish dotted İ)
        return title.prefix(1).uppercased() + title.dropFirst()
    }
}

extension Meal: Transferable {
    /// The summary of the meal used when copying, sharing or dragging the meal, with the title as shown on the row
    var summary: String {
        [displayTitle, name, description].compactMap { $0 }.joined(separator: "\n")
    }

    /// The transfer representation of the meal
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.summary)
    }
}

extension Meal {
    /// An example meal for testing purposes
    static let example = Meal(
        title: "Example Meal",
        name: "Some good food",
        description: "Some very good ingredients prepared with love",
        // swiftlint:disable:next line_length
        imageURL: .init(string: "https://images.squarespace-cdn.com/content/v1/5b5aa0922487fd1ce32c117a/1547765015801-FSR1DVSKCZU3PAYWIRQG/broccoli.jpg"),
        price: .example,
        mealType: [
            .vegetarian
        ],
        meatType: [
            .beef,
            .pork
        ],
        allergen: [
            .gluten,
            .eggs
        ]
    )
}
