import Foundation

enum CSVExporter {
    struct Row {
        let date: Date
        let title: String
        let category: String
        let amount: Decimal
        let isExpense: Bool
        let note: String
    }

    static func csv(_ rows: [Row]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        var lines = ["date,title,category,type,amount,note"]
        for row in rows.sorted(by: { $0.date < $1.date }) {
            let signed = row.isExpense ? -row.amount : row.amount
            lines.append([
                formatter.string(from: row.date),
                escape(row.title),
                escape(row.category),
                row.isExpense ? "expense" : "income",
                NSDecimalNumber(decimal: signed).stringValue,
                escape(row.note),
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// RFC 4180 quoting, plus a leading apostrophe on values a spreadsheet would treat as a formula.
    static func escape(_ value: String) -> String {
        var v = value
        if let first = v.first, "=+-@".contains(first) { v = "'" + v }
        if v.contains(",") || v.contains("\"") || v.contains("\n") {
            return "\"" + v.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return v
    }
}
