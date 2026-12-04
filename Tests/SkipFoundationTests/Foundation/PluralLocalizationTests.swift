// Copyright 2023–2026 Skip
import Foundation
import XCTest

/// Load real stringsdict resources and format their localized values. No ICU
/// pattern rewriting is performed by these tests.
final class PluralLocalizationTests: XCTestCase {
    private let counts = [0, 1, 2, 11, 21, 50, 1000, 1001]

    private func withCatalog(_ language: String, _ body: (Bundle, Locale) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = root.appendingPathComponent("\(language).lproj")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let categories: [String]
        switch language {
        case "pl": categories = ["one", "few", "many", "other"]
        case "ar": categories = ["zero", "one", "two", "few", "many", "other"]
        case "ja": categories = ["other"]
        default: categories = ["one", "other"]
        }
        let formats = [
            "grouped": "%lld",
            "positional": "%1$d / %1$d",
            "reordered": "%2$lld / %1$lld / %2$lld",
            "sequential": "%lld / %lld",
            "pipe": "units|%lld",
            "literal": "\u{1F6E1} Commander's {0,number,# } # 100%%: %1$lld / %1$lld",
            "adjacent": "{}#|'%1$lld",
            "omitted": "no count"
        ]
        var entries = ""
        for (key, format) in formats {
            let variants = categories.map { category in
                let value = key == "grouped" ? "\(language):\(category):\(format)" : format
                return "<key>\(category)</key><string>\(value)</string>"
            }.joined()
            entries += """
            <key>\(key)</key><dict>
            <key>NSStringLocalizedFormatKey</key><string>%#@count@</string>
            <key>count</key><dict>
            <key>NSStringFormatSpecTypeKey</key><string>NSStringPluralRuleType</string>
            <key>NSStringFormatValueTypeKey</key><string>lld</string>
            \(variants)</dict></dict>
            """
        }
        let dictionary = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>\(entries)</dict></plist>
        """
        try dictionary.write(to: url.appendingPathComponent("Localizable.stringsdict"), atomically: true, encoding: .utf8)
        try #"""
        "Combination" = "%3$@ / %1$@ / %2$@ / %1$@";
        "plain %lld" = "units|%lld Commander's {#} 100%%";
        """#.write(to: url.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8)
        let identifiers = ["en": "en_US", "pl": "pl_PL", "ar": "ar_EG", "ja": "ja_JP"]
        let locale = Locale(identifier: identifiers[language]!)
        #if SKIP
        // localizedStringWithFormat uses the current locale. Restore the test
        // process default even if a malformed pattern throws.
        let previous = java.util.Locale.getDefault()
        java.util.Locale.setDefault(locale.platformValue)
        defer { java.util.Locale.setDefault(previous) }
        #endif
        try body(XCTUnwrap(Bundle(url: url)), locale)
    }

    private func localized(_ key: String, bundle: Bundle, locale: Locale) -> String {
        #if SKIP
        // The raw-key overload returns the format for localizedStringWithFormat;
        // the interpolation overload applies ordinary printf formatting itself.
        return String(localized: key, bundle: bundle, locale: locale)
        #else
        return String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key),
            locale: locale, bundle: .atURL(bundle.bundleURL)))
        #endif
    }

    private func formatted(_ key: String, count: Int, bundle: Bundle, locale: Locale) -> String {
        let format = localized(key, bundle: bundle, locale: locale)
        #if SKIP
        return String.localizedStringWithFormat(format, Int64(count))
        #else
        return String(format: format, locale: locale, Int64(count))
        #endif
    }

    private func expectedNumbers(_ language: String) -> [String] {
        switch language {
        case "ar": return ["٠", "١", "٢", "١١", "٢١", "٥٠", "١٬٠٠٠", "١٬٠٠١"]
        case "pl":
            #if SKIP
            return ["0", "1", "2", "11", "21", "50", "1\u{00A0}000", "1\u{00A0}001"]
            #else
            // Apple's Polish formatter groups only from five digits.
            return ["0", "1", "2", "11", "21", "50", "1000", "1001"]
            #endif
        default: return ["0", "1", "2", "11", "21", "50", "1,000", "1,001"]
        }
    }

    private func expectedCategories(_ language: String) -> [String] {
        switch language {
        case "pl": return ["many", "one", "few", "many", "many", "many", "many", "many"]
        case "ar": return ["zero", "one", "two", "many", "many", "many", "other", "other"]
        case "ja": return counts.map { _ in "other" }
        default: return ["other", "one", "other", "other", "other", "other", "other", "other"]
        }
    }

    func testRegionalIntegerGrouping() throws {
        for language in ["en", "pl", "ar", "ja"] {
            try withCatalog(language) { bundle, locale in
                let numbers = expectedNumbers(language)
                let categories = expectedCategories(language)
                for (index, count) in counts.enumerated() {
                    let actual = formatted("grouped", count: count, bundle: bundle, locale: locale)
                    let expected = "\(language):\(categories[index]):\(numbers[index])"
                    print("plural grouping \(language) \(count): \(actual) [expected \(expected)]")
                    XCTAssertEqual(actual, expected)
                    XCTAssertEqual(formatted("positional", count: count, bundle: bundle, locale: locale),
                                   "\(numbers[index]) / \(numbers[index])")
                }
                for key in ["reordered", "sequential"] {
                    let format = localized(key, bundle: bundle, locale: locale)
                    #if SKIP
                    let pair = String.localizedStringWithFormat(format, Int64(1001), Int64(2))
                    #else
                    let pair = String(format: format, locale: locale, Int64(1001), Int64(2))
                    #endif
                    let expected = key == "reordered"
                        ? "\(numbers[2]) / \(numbers[7]) / \(numbers[2])"
                        : "\(numbers[7]) / \(numbers[2])"
                    XCTAssertEqual(pair, expected)
                }
                // Independent selectors are formatted before a reordered,
                // repeated composition, as in Wargambit's compound copy.
                let first = formatted("grouped", count: 1, bundle: bundle, locale: locale)
                let second = formatted("grouped", count: 2, bundle: bundle, locale: locale)
                let third = formatted("grouped", count: 1001, bundle: bundle, locale: locale)
                let combined = String(format: localized("Combination", bundle: bundle, locale: locale), first, second, third)
                let one = "\(language):\(categories[1]):\(numbers[1])"
                let two = "\(language):\(categories[2]):\(numbers[2])"
                let many = "\(language):\(categories[7]):\(numbers[7])"
                XCTAssertEqual(combined, "\(many) / \(one) / \(two) / \(one)")
            }
        }
    }

    func testLiteralPipeBeforeInteger() throws {
        for language in ["en", "pl", "ar", "ja"] {
            try withCatalog(language) { bundle, locale in
                for (index, count) in counts.enumerated() {
                    let actual = formatted("pipe", count: count, bundle: bundle, locale: locale)
                    print("plural pipe \(language) \(count): \(actual)")
                    XCTAssertEqual(actual, "units|\(expectedNumbers(language)[index])")
                }
            }
        }
    }

    func testPluralLiterals() throws {
        for language in ["en", "pl", "ar", "ja"] {
            try withCatalog(language) { bundle, locale in
                for (index, count) in counts.enumerated() {
                    let number = expectedNumbers(language)[index]
                    XCTAssertEqual(formatted("literal", count: count, bundle: bundle, locale: locale),
                        "\u{1F6E1} Commander's {0,number,# } # 100%: \(number) / \(number)")
                    XCTAssertEqual(formatted("adjacent", count: count, bundle: bundle, locale: locale), "{}#|'\(number)")
                    XCTAssertEqual(formatted("omitted", count: count, bundle: bundle, locale: locale), "no count")
                }
            }
        }
    }

    func testPlainFormatting() throws {
        for language in ["en", "pl", "ar", "ja"] {
            try withCatalog(language) { bundle, locale in
                // The ordinary printf path must not acquire ICU escaping or grouping.
                let plain = String(localized: "plain \(Int64(1000))", bundle: bundle, locale: locale)
                #if SKIP
                let number = language == "ar" ? "١٠٠٠" : "1000"
                #else
                let number = expectedNumbers(language)[6]
                #endif
                XCTAssertEqual(plain, "units|\(number) Commander's {#} 100%")
            }
        }
    }
}
