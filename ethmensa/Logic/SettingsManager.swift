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

import Combine
import Foundation

#if !APPCLIP && !os(watchOS)
import UserNotifications
#endif

#if !APPCLIP && !os(watchOS) && !os(visionOS)
import CoreLocation
#endif

/// Responsible for managing the settings of the application.
class SettingsManager: ObservableObject, @unchecked Sendable {
    /// A singleton instance of `SettingsManager` to manage mensa data.
    ///
    /// Use `SettingsManager.shared` to access the shared instance.
    static let shared = SettingsManager()

    /// A shared instance of `UserDefaults` configured with the specified app group suite name.
    /// This instance is used to store and retrieve user settings across different parts of the app.
    /// - Note: This instance is also used outside this class.
    let udf = UserDefaults(suiteName: .userDefaultsGroup)!

    /// A reference to the default instance of `NSUbiquitousKeyValueStore`.
    /// This is used to store key-value pairs in iCloud, allowing them to be shared across the user's devices.
    ///
    /// - Note: This instance is used outside of this class as well.
    let kvs = NSUbiquitousKeyValueStore.default

    /// An enumeration representing different prefixes.
    /// Conforms to `String` and `CaseIterable` protocols.
    enum Prefix: String, CaseIterable {
        /// Represents the key for application settings in the settings manager.
        /// This case is used to identify and access the app settings stored in the application.
        /// - Note: The raw value for this case is "AppSettings".
        case appSettings = "AppSettings"

        /// Represents the key for settings related to the WhatsNewKit Swift Package.
        /// - Note: The raw value for this case is "WhatsNewKit".
        case whatsNewKit = "WhatsNewKit"

        /// Checks if the given key has a prefix that matches any of the raw values of the enum cases.
        /// - Parameter key: The string to check for a matching prefix.
        /// - Returns: A Boolean value indicating whether the key has a matching prefix.
        static func isPrefixMatching(key: String) -> Bool {
            Self.allCases.contains { key.hasPrefix($0.rawValue) }
        }

        /// Generates a unique key for UserDefaults based on the provided `UDKVSKeys` enum value.
        /// - Parameter key: The `UDKVSKeys` enum value to be used for generating the key.
        /// - Returns: A `String` representing the unique key for UserDefaults.
        fileprivate func udfKey(for key: UDKVSKeys) -> String {
            "\(self.rawValue)-\(key.rawValue)"
        }
    }

    /// An enumeration representing the keys used for storing values in UserDefaults.
    /// Each case corresponds to a specific key used in the app's settings.
    ///
    /// - Note: The raw value of each case is a PascalCase `String` representing the actual key.
    fileprivate enum UDKVSKeys: String {
        case firstLaunch = "FirstLaunch"
        case location = "Location"
        case onboarding = "Onboarding"
        case hideMensaWithNoMenus = "HideMensaWithNoMenus"
        case mensaCellType = "MensaCellType"
        case priceType = "PriceType"
        case notifications = "Notifications"
        case notificationsSound = "NotificationsSound"
        case sortBy = "SortBy"
        case notificationsTime = "NotificationsTime"
        case mensaShowType = "MensaShowType"
        case campusType = "CampusType"
        case cloudKitForSettings = "CloudKitForSettings"
        case showAllergens = "ShowAllergens"
        case allergens = "Allergens"
    }

#if !APPCLIP && !os(watchOS) && !os(visionOS)
    @Published var location: Bool
#endif

    @Published var completedFirstLaunch: Bool
    @Published var completedOnboarding: Bool
    @Published var hideMensaWithNoMenus: Bool
    @Published var mensaCellType: MensaCellType
    @Published var priceType: PriceType
    @Published var notifications: Bool
    @Published var notificationsSound: String
    @Published var sortBy: SortType
    @Published var notificationsTime: Date
    @Published var mensaShowType: MensaShowType
    @Published var mensaLocationType: Campus.CampusType
    @Published var cloudkitForSettings: Bool
    @Published var showAllergens: Bool
    @Published var allergens: [Allergen]
    private var subscribers: Set<AnyCancellable> = []

    // swiftlint:disable:next function_body_length
    init() {
        completedFirstLaunch = udf.bool(forKey: Prefix.appSettings.udfKey(for: .firstLaunch))
#if !APPCLIP && !os(watchOS) && !os(visionOS)
        location = udf.bool(forKey: Prefix.appSettings.udfKey(for: .location))
#endif
        completedOnboarding = udf.bool(forKey: Prefix.appSettings.udfKey(for: .onboarding))
        hideMensaWithNoMenus = udf.bool(
            forKey: Prefix.appSettings.udfKey(for: .hideMensaWithNoMenus)
        )
        if let mensaCellTypeRaw = udf.string(
            forKey: Prefix.appSettings.udfKey(for: .mensaCellType)
        ),
           let mensaCellType = MensaCellType(rawValue: mensaCellTypeRaw) {
            self.mensaCellType = mensaCellType
        } else {
            udf.set(
                MensaCellType.standard.rawValue,
                forKey: Prefix.appSettings.udfKey(for: .mensaCellType)
            )
            self.mensaCellType = .standard
        }
        if let priceTypeRaw = udf.string(
            forKey: Prefix.appSettings.udfKey(for: .priceType)
        ),
           let priceType = PriceType(rawValue: priceTypeRaw) {
            self.priceType = priceType
        } else {
            udf.set(
                PriceType.all.rawValue,
                forKey: Prefix.appSettings.udfKey(for: .priceType)
            )
            self.priceType = .all
        }
        notifications = udf.bool(forKey: Prefix.appSettings.udfKey(for: .notifications))
        let preferCloud = udf.bool(forKey: Prefix.appSettings.udfKey(for: .cloudKitForSettings))
        cloudkitForSettings = preferCloud
        let udf = udf, kvs = kvs
        let stored = { (key: UDKVSKeys) in
            Self.storedValue(for: key, udf: udf, kvs: kvs, preferCloud: preferCloud)
        }
        notificationsSound = stored(.notificationsSound) as? String ?? "default"
        if let sortByRaw = stored(.sortBy) as? String,
           let sortBy = SortType(rawValue: sortByRaw) {
            self.sortBy = sortBy
        } else {
            self.sortBy = .def
        }
        if let array = stored(.notificationsTime) as? [Int],
           array.count >= 2,
           let notificationsTime = Date.fromInt(hour: array[0], minute: array[1]) {
            self.notificationsTime = notificationsTime
        } else {
            self.notificationsTime = .fromInt(hour: 11, minute: 0) ?? .now
        }
        if let mensaShowTypeRaw = stored(.mensaShowType) as? String,
           let mensaShowType = MensaShowType(rawValue: mensaShowTypeRaw) {
            self.mensaShowType = mensaShowType
        } else {
            self.mensaShowType = .all
        }
        if let mensaLocationTypeRaw = stored(.campusType) as? String,
           let mensaLocationType = Campus.CampusType(rawValue: mensaLocationTypeRaw) {
            self.mensaLocationType = mensaLocationType
        } else {
            self.mensaLocationType = .all
        }
        showAllergens = stored(.showAllergens) as? Bool ?? false
        if let allergensRaw = stored(.allergens) as? [String] {
            self.allergens = allergensRaw.compactMap { Allergen(rawValue: $0) }
        } else {
            self.allergens = []
        }
        setupCombine()
        synchronize()
    }

    // swiftlint:disable:next function_body_length
    private func setupCombine() {
        $completedFirstLaunch.sink { newValue in
            self.udf.set(
                newValue,
                forKey: Prefix.appSettings.udfKey(for: .firstLaunch)
            )
        }.store(in: &subscribers)
#if !APPCLIP && !os(watchOS) && !os(visionOS)
        $location.sink { newValue in
            if newValue {
                GeofencingManager.shared.startGeofencingManager()
            } else {
                GeofencingManager.shared.stopGeofencingManager()
            }
            self.udf.set(
                newValue,
                forKey: Prefix.appSettings.udfKey(for: .location)
            )
        }.store(in: &subscribers)
        $completedOnboarding.sink { newValue in
            self.udf.set(
                newValue,
                forKey: Prefix.appSettings.udfKey(for: .onboarding)
            )
        }.store(in: &subscribers)
        $hideMensaWithNoMenus.sink { newValue in
            self.udf.set(
                newValue,
                forKey: Prefix.appSettings.udfKey(for: .hideMensaWithNoMenus)
            )
        }.store(in: &subscribers)
        $mensaCellType.sink { newValue in
            self.udf.set(
                newValue.rawValue,
                forKey: Prefix.appSettings.udfKey(for: .mensaCellType)
            )
        }.store(in: &subscribers)
        $priceType.sink { newValue in
            self.udf.set(
                newValue.rawValue,
                forKey: Prefix.appSettings.udfKey(for: .priceType)
            )
        }.store(in: &subscribers)
        $notifications.sink { newValue in
            self.udf.set(
                newValue,
                forKey: Prefix.appSettings.udfKey(for: .notifications)
            )
        }.store(in: &subscribers)
        $notificationsSound.sink { newValue in
            self.store(newValue, for: .notificationsSound)
        }.store(in: &subscribers)
        $sortBy.sink { newValue in
            self.store(newValue.rawValue, for: .sortBy)
        }.store(in: &subscribers)
        $notificationsTime.sink { newValue in
            self.store([newValue.hour, newValue.minute], for: .notificationsTime)
        }.store(in: &subscribers)
        $mensaShowType.sink { newValue in
            self.store(newValue.rawValue, for: .mensaShowType)
        }.store(in: &subscribers)
        $mensaLocationType.sink { newValue in
            self.store(newValue.rawValue, for: .campusType)
        }.store(in: &subscribers)
        $cloudkitForSettings.sink { newValue in
            self.udf.set(
                newValue,
                forKey: Prefix.appSettings.udfKey(for: .cloudKitForSettings)
            )
        }.store(in: &subscribers)
        $showAllergens.sink { newValue in
            self.store(newValue, for: .showAllergens)
        }.store(in: &subscribers)
        $allergens.sink { newValue in
            self.store(newValue.map(\.rawValue), for: .allergens)
        }.store(in: &subscribers)
#endif
    }

    /// Reads a setting that syncs through iCloud from the iCloud key-value store or the local copy in the app-group
    /// `UserDefaults`, whichever has a value. With iCloud sync on, the key-value store comes first, so changes made on
    /// other devices win; with it off, the local copy does.
    ///
    /// Without an iCloud account the key-value store keeps nothing across launches, so the local copy is what makes
    /// these settings survive a relaunch.
    private static func storedValue(
        for key: UDKVSKeys,
        udf: UserDefaults,
        kvs: NSUbiquitousKeyValueStore,
        preferCloud: Bool
    ) -> Any? {
        let key = Prefix.appSettings.udfKey(for: key)
        return preferCloud
            ? kvs.object(forKey: key) ?? udf.object(forKey: key)
            : udf.object(forKey: key) ?? kvs.object(forKey: key)
    }

    /// Stores a setting that syncs through iCloud, in the app-group `UserDefaults` and in the iCloud key-value store.
    private func store(_ value: Any, for key: UDKVSKeys) {
        let key = Prefix.appSettings.udfKey(for: key)
        udf.set(value, forKey: key)
        kvs.set(value, forKey: key)
        synchronize()
    }

    /// Synchronizes the settings with the cloud if the `cloudkitForSettings` flag is enabled.
    /// If `cloudkitForSettings` is true, it calls the `synchronize` method on the `kvs` object.
    func synchronize() {
        if cloudkitForSettings {
            kvs.synchronize()
        }
    }

#if !APPCLIP && !os(watchOS)
    /// Resets OS permissions if needed by checking the authorization status of notifications and location services.
    ///
    /// This function performs the following checks:
    /// - If notification permissions are not authorized, it sets the `notifications` property to `false`.
    /// - If location permissions are not authorized (except on visionOS), it sets the `location` property to `false`.
    ///
    /// - Important: This function does not apply to App Clips and watchOS.
    func osPermissionsResetIfNeeded() async {
        if await UNUserNotificationCenter
            .current()
            .notificationSettings()
            .authorizationStatus != .authorized {
            await MainActor.run {
                notifications = false
            }
        }
#if !os(visionOS)
        if CLLocationManager()
            .authorizationStatus != .authorizedAlways {
            await MainActor.run {
                location = false
            }
        }
#endif
    }
#endif
}
