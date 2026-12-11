import Foundation

enum Money {
    static var currencyCode: String {
        UserDefaults.standard.string(forKey: "currencyCode") ?? Locale.current.currency?.identifier ?? "USD"
    }

    static func format(_ value: Decimal, signed: Bool = false, code: String = Money.currencyCode) -> String {
        var style = Decimal.FormatStyle.Currency(code: code)
        if signed { style = style.sign(strategy: .always(showZero: false)) }
        return value.formatted(style)
    }

    /// Parses user input like "12.5", "$1,200.00" or "1 200,50" into a Decimal.
    static func parse(_ text: String, locale: Locale = .current) -> Decimal? {
        let separator = locale.decimalSeparator ?? "."
        var cleaned = text.filter { $0.isNumber || String($0) == separator || $0 == "." || $0 == "," }
        // Treat the last separator as the decimal point; drop the rest as grouping.
        if let last = cleaned.lastIndex(where: { $0 == "." || $0 == "," }) {
            let integer = cleaned[..<last].filter(\.isNumber)
            let fraction = cleaned[cleaned.index(after: last)...].filter(\.isNumber)
            cleaned = fraction.count <= 2 ? "\(integer).\(fraction)" : "\(integer)\(fraction)"
        }
        guard !cleaned.isEmpty, let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return value > 0 ? value.rounded(2) : nil
    }
}
