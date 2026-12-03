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

import SwiftUI
import URLImage

struct MealCellView: View {

    @EnvironmentObject var navigationManager: NavigationManager

    var meal: Meal

    var body: some View {
        VStack(alignment: .leading) {
            MealNameAndPriceView(meal: meal)
            MealDescriptionAndImageView(meal: meal)
            AllergeneTextView(meal: meal)
        }
        .environmentObject(navigationManager)
        .padding(.vertical, 10)
        .draggable(meal)
        .contextMenu {
            Button("COPY", systemImage: "doc.on.clipboard") {
                UIPasteboard.general.string = meal.summary
            }
            ShareLink(item: meal.summary)
        }
    }

    private struct MealNameAndPriceView: View {

        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        var meal: Meal

        private var mealTypeImageAndColors: [MealType.ImageAndColor] {
            meal.mealType?.compactMap(\.imageAndColor) ?? []
        }
        private var meatTypeImageAndColors: [MeatType.ImageAndColor] {
            meal.meatType?.compactMap(\.imageAndColor) ?? []
        }

        var body: some View {
            if dynamicTypeSize.isAccessibilitySize {
                // One line can't hold the title, icons and price at accessibility sizes,
                // so the price goes below and both wrap instead of truncating
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(meal.displayTitle)
                            .bold()
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.trailing, 4)
                        icons
                    }
                    if let priceText = meal.price?.getString() {
                        // A zero-width space after each slash lets the prices wrap between
                        // amounts instead of in the middle of one, and a no-break space keeps
                        // the last amount together with its currency
                        Text(
                            priceText
                                .replacingOccurrences(of: "/", with: "/\u{200B}")
                                .replacingOccurrences(of: " ", with: "\u{00A0}")
                        )
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                HStack {
                    Text(meal.displayTitle)
                        .bold()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.trailing, 4)
                    icons
                    Spacer()
                    if let priceText = meal.price?.getString() {
                        Text(priceText)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
            }
        }

        @ViewBuilder
        private var icons: some View {
            ForEach(mealTypeImageAndColors) { mealTypeImageAndColor in
                mealTypeImageAndColor.image
                    .foregroundStyle(mealTypeImageAndColor.color)
                    .fontWeight(.semibold)
                    .accessibilityLabel(mealTypeImageAndColor.accessibilityLabel)
            }
            ForEach(meatTypeImageAndColors) { meatTypeImageAndColor in
                meatTypeImageAndColor.image
                    .resizable()
                    .scaledToFit()
                    .frame(height: 23)
                    .foregroundStyle(meatTypeImageAndColor.color)
                    .accessibilityLabel(meatTypeImageAndColor.accessibilityLabel)
            }
        }
    }

    private struct MealDescriptionAndImageView: View {

        @EnvironmentObject var navigationManager: NavigationManager

        var meal: Meal

        var body: some View {
            HStack {
                VStack(alignment: .leading) {
                    if let name = meal.name {
                        Text(name)
                            .bold()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let description = meal.description {
                        Text(description)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer()
                if let url = meal.imageURL {
                    Button {
                        navigationManager.imagePopoverURL = url
                        navigationManager.imagePopoverShown = true
                    } label: {
                        Group {
                            URLImage(url: url) {
                                Color.gray
                            } inProgress: { _ in
                                Color.gray
                            } failure: { _, _ in
                                Image(.appIconRoundedForUserVersion)
                                    .resizable()
                            } content: { image in
                                image
                                    .resizable()
                            }
                        }
                        .scaledToFill()
                        .frame(width: 60, height: 60)
                        .clipped()
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(photoAccessibilityLabel)
                }
            }
        }

        /// The thumbnail has no text, so VoiceOver otherwise skips the button and the fullscreen photo is unreachable
        private var photoAccessibilityLabel: Text {
            if let name = meal.name?.trimmingCharacters(in: .whitespaces), !name.isEmpty {
                return Text("PHOTO_OF_\(name)")
            }
            return Text("PHOTO")
        }
    }

    private struct AllergeneTextView: View {

        var meal: Meal

        var body: some View {
            if let allergen = meal.allergen,
               SettingsManager.shared.showAllergens,
               !allergen.isEmpty {
                let string = allergen.map(\.localizedString).joined(separator: ", ")
                Text("CONTAINS:_\(string)")
                    .font(.callout)
                    .italic()
                    .foregroundStyle(.gray)
            }
        }
    }
}

#Preview {
    List {
        MealCellView(meal: .example)
            .environmentObject(NavigationManager.example)
    }
}
