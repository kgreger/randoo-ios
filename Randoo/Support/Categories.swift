import SwiftUI

/// The kinds of place from the web app's taxonomy.json, with an SF Symbol
/// each. The label is looked up as "categories.<id>" in the string catalog.
enum Categories {
    private static let symbols: [String: String] = [
        // water
        "water_tap": "drop.fill",
        "fountain": "drop.triangle.fill",
        "spring": "leaf.fill",
        "cemetery_tap": "cross.fill",
        // food
        "restaurant": "fork.knife",
        "fast_food": "takeoutbag.and.cup.and.straw.fill",
        "snack_bar": "takeoutbag.and.cup.and.straw",
        "cafe": "cup.and.saucer.fill",
        "ice_cream": "snowflake",
        "bakery": "birthday.cake.fill",
        "butcher": "fork.knife.circle.fill",
        // shops
        "supermarket": "cart.fill",
        "kiosk": "storefront.fill",
        "grocery": "basket.fill",
        "fuel_station": "fuelpump.fill",
        // bike
        "bike_shop": "bicycle",
        "bike_repair": "wrench.and.screwdriver.fill",
        // lodging
        "hotel": "building.2.fill",
        "guest_house": "house.fill",
        "hostel": "bed.double.fill",
        "camp_site": "tent.fill",
        "hut_staffed": "house.lodge.fill",
        // rest
        "shelter": "umbrella.fill",
        "hut_open": "mountain.2.fill",
        "bus_stop": "bus.fill",
        "train_station": "tram.fill",
        "picnic": "tree.fill",
        "toilet": "toilet.fill",
        "shower": "shower.fill",
        "pharmacy": "pills.fill",
        "atm": "banknote.fill",
        // set by hand in the web app
        "control": "flag.checkered",
        "waypoint": "mappin",
    ]

    static func symbol(_ id: String) -> String { symbols[id] ?? "mappin" }

    static func name(_ id: String) -> String {
        let key = "categories.\(id)"
        let value = Localized.string(key)
        return value == key ? id : value
    }
}

/// Short notes from a point's opening hours and the few tags it carries, as in
/// the web app's poiBadges.ts. Labels are "badges.<kind>".
enum PoiBadges {
    static let alwaysOpen = "badges.always_open"

    static func keys(for poi: Poi, categoryId: String) -> [String] {
        let a = poi.attributes ?? [:]
        var badges: [String] = []
        if OpeningHours.isAlwaysOpen(poi) { badges.append("always_open") }
        if categoryId == "fuel_station", let shop = a["shop"], shop != "no" { badges.append("shop") }
        if a["fee"] == "yes" { badges.append("fee") }
        if categoryId == "spring", a["drinking_water"] != "yes" { badges.append("unchecked") }
        if let seasonal = a["seasonal"], seasonal != "no" { badges.append("seasonal") }
        return badges.map { "badges.\($0)" }
    }
}

/// Looks up a key built at runtime. String(localized:) would turn an
/// interpolated key into "prefix.%@" and miss it.
enum Localized {
    static func string(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }
}
