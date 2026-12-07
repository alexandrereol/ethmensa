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
import os.log

class ETHAPI: APIProtocol {
    static let shared = ETHAPI()
    private let logger = Logger(
        subsystem: Bundle.main.safeIdentifier,
        category: String(describing: ETHAPI.self)
    )

    private let host = "idapps.ethz.ch"
    private let endpoint = "https://idapps.ethz.ch/cookpit-pub-services/v1/weeklyrotas"
    private let cache = APICache<ETHMensaAnswer>(name: "eth_weekly_rotas")

    private var language: String {
        Bundle.main.preferredLocalizations.first == "de" ? "de" : "en"
    }

    private var apiValidAfterDate: Date? {
        Calendar.current.date(
            from: Calendar.current.dateComponents(
                [.yearForWeekOfYear, .weekOfYear],
                from: .now
            )
        )
    }
    private var apiValidBeforeDate: Date? {
        if let apiValidAfterDate,
           let startOfNextWeek = Calendar.current.date(
            byAdding: .weekOfYear,
            value: 1,
            to: apiValidAfterDate
           ) {
            Calendar.current.date(
                byAdding: .day,
                value: 7,
                to: startOfNextWeek
            )
        } else {
            nil
        }
    }

    func get() async -> [Mensa] {
        let legacyMensas = await ETHAPILegacy.shared.get()
        guard !legacyMensas.isEmpty else {
            logger.critical("\(#function): legacyMensas is empty")
            return []
        }
        let acceptLanguage = Bundle.main.preferredLocalizations.first == "de" ? "de-DE;de;q=0.9" : "en-EN,en;q=0.9"
        var downloadedAnswer: ETHMensaAnswer?
        if let apiValidAfterDate, let apiValidBeforeDate {
            downloadedAnswer = await download(
                language: language,
                acceptLanguage: acceptLanguage,
                validAfter: DateFormatter.getETHIDApps.string(from: apiValidAfterDate),
                validBefore: DateFormatter.getETHIDApps.string(from: apiValidBeforeDate)
            )
        }
        // An answer without weekly rotas is an error response, so it neither replaces the cache nor the cached Mensas
        if downloadedAnswer?.weeklyRotaArray == nil {
            downloadedAnswer = nil
        }
        if let downloadedAnswer {
            cache.write(downloadedAnswer, language: language)
        }
        // Falls back to the last download if it is from this week
        guard let mensaAnswer = downloadedAnswer ?? cache.read(language: language) else {
            logger.critical("\(#function): Could not download ETH data")
            return []
        }
        return convert(mensaAnswer, legacyMensas: legacyMensas)
    }

    func cached() async -> [Mensa]? {
        guard let legacyMensas = await ETHAPILegacy.shared.cached(),
              let mensaAnswer = cache.read(language: language) else {
            return nil
        }
        return convert(mensaAnswer, legacyMensas: legacyMensas)
    }

    // swiftlint:disable:next function_body_length
    private func convert(_ mensaAnswer: ETHMensaAnswer, legacyMensas: [Mensa]) -> [Mensa] {
        guard let weeklyRotaArray = mensaAnswer.weeklyRotaArray?.filter(\.isValidToday) else {
            logger.critical("\(#function): Could not get the weekly rotas")
            return []
        }
        var mensaArray: [Mensa] = []
        for weeklyRota in weeklyRotaArray {
            guard let dayOfWeekArray = weeklyRota.dayOfWeekArray else {
                continue
            }
            var parsedMealTimeArray: [MealTime] = []
            for weekDay in dayOfWeekArray {
                for openingHour in weekDay.openingHourArray ?? [] {
                    for mealTime in openingHour.mealTimeArray?.sorted() ?? [] {
                        guard let lineArray = mealTime.lineArray else {
                            continue
                        }
                        let parsedMealArray: [Meal] = lineArray.compactMap { menuLine in
                            mapMeal(fromETHMenuLine: menuLine)
                        }
                        guard !parsedMealArray.isEmpty else {
                            continue
                        }
                        parsedMealTimeArray.append(
                            .init(
                                weekdayCode: weekDay.dayOfWeekCode,
                                startDateComponents: .fromStringSeparatedByColon(
                                    string: mealTime.timeFrom ?? ""
                                ),
                                endDateComponents: .fromStringSeparatedByColon(
                                    string: mealTime.timeTo ?? ""
                                ),
                                type: mealTime.name,
                                meals: parsedMealArray
                            )
                        )
                    }
                }
            }
            guard let facilityID = weeklyRota.facilityID,
                  let legacyMensa = legacyMensas.first(where: { $0.facilityID == facilityID }) else {
                logger.critical("\(#function): Could not get legacyMensa for facilityID \(weeklyRota.facilityID ?? -1)")
                continue
            }
            mensaArray.append(
                .init(
                    provider: .eth,
                    facilityID: facilityID,
                    name: legacyMensa.name,
                    location: legacyMensa.location,
                    webURL: legacyMensa.webURL,
                    imageURL: legacyMensa.imageURL,
                    mealTimes: parsedMealTimeArray
                )
            )
        }
        for legacyMensa in legacyMensas where !mensaArray.contains(legacyMensa) {
            mensaArray.append(legacyMensa)
        }
        return mensaArray
    }

    private func download(
        language: String,
        acceptLanguage: String,
        validAfter: String,
        validBefore: String
    ) async -> ETHMensaAnswer? {
        let params = [
            ("client-id", "ethz-wcms"),
            ("lang", language),
            ("rs-first", "0"),
            ("rs-size", "50"),
            ("valid-after", validAfter),
            ("valid-before", validBefore)
        ].map { "\($0)=\($1)" }.joined(separator: "&")
        guard let url = "\(self.endpoint)?\(params)".toURL() else {
            logger.critical("\(#function): Could not create URL from endpoint")
            return nil
        }
        let result = await API.shared.perform(
            url,
            host: host,
            headers: [
                "Accept": "application/json",
                "Accept-Language": acceptLanguage
            ],
            resultType: ETHMensaAnswer.self
        )
        switch result {
        case .success(let mensa):
            return mensa
        case .failure(let error):
            logger.critical("\(#function): \(error)")
            return nil
        }
    }

    private func mapMeal(fromETHMenuLine menuLine: ETHLineArray) -> Meal? {
        guard let meal = menuLine.meal else {
            logger.info("\(#function): meal data is nil for menuLine \(menuLine.name ?? "unknown")")
            return nil
        }
        let mealTitle = menuLine.name ?? String(localized: "MENU")
        let mealName = meal.name
        let mealDescription = meal.description?
            .replacingOccurrences(of: "|\n", with: "| ")
            .replacingOccurrences(of: "\n", with: " | ")
        let mealImageURL: URL? = if let imageURL = meal.imageURL {
            imageURL.appending("?client-id=ethz-wcms").toURL()
        } else {
            nil
        }
        // Closed lines come with an empty price array and show no price
        let mealPrice = Price.ifAny(
            student: meal.mealPriceArray?.first?.price,
            staff: meal.mealPriceArray?.second?.price,
            extern: meal.mealPriceArray?.third?.price
        )
        let mealType: [MealType]? = meal.mealClassArray?.compactMap(\.desc).compactMap {
            MealType.fromETHString($0)
        }
        let meatType: [MeatType]? = meal.meatTypeArray?.compactMap(\.desc).compactMap {
            MeatType.fromETHString($0)
        }
        let allergen: [Allergen]? = meal.allergenArray?.compactMap {
            Allergen.fromETH(code: $0.code, desc: $0.desc)
        }.unique
        return .init(
            title: mealTitle,
            name: mealName,
            description: mealDescription,
            imageURL: mealImageURL,
            price: mealPrice,
            mealType: mealType,
            meatType: meatType,
            allergen: allergen
        )
    }
}
