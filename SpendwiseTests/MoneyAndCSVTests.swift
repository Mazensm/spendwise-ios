import SwiftData
import XCTest
@testable import Spendwise

final class MoneyParsingTests: XCTestCase {
    let us = Locale(identifier: "en_US")
    func dec(_ s: String) -> Decimal { Decimal(string: s, locale: Locale(identifier: "en_US_POSIX"))! }

    func testParsesCommonInputs() {
        XCTAssertEqual(Money.parse("12", locale: us), 12)
        XCTAssertEqual(Money.parse("12.5", locale: us), dec("12.5"))
        XCTAssertEqual(Money.parse("$1,200.75", locale: us), dec("1200.75"))
        XCTAssertEqual(Money.parse("1.200,75", locale: Locale(identifier: "de_DE")), dec("1200.75"))
        XCTAssertEqual(Money.parse("3.999", locale: us), 3999) // three digits after a separator = grouping
    }

    func testThreeDigitFractionsAreTreatedAsGrouping() {
        XCTAssertEqual(Money.parse("9.995", locale: us), 9995) // grouping, not cents
        XCTAssertEqual(Money.parse("9.99", locale: us), dec("9.99"))
    }

    func testRejectsInvalidAmounts() {
        XCTAssertNil(Money.parse("", locale: us))
        XCTAssertNil(Money.parse("abc", locale: us))
        XCTAssertNil(Money.parse("0", locale: us))
        XCTAssertNil(Money.parse("0.00", locale: us))
    }
}

final class CSVExporterTests: XCTestCase {
    func testHeaderSignsAndOrder() {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let csv = CSVExporter.csv([
            .init(date: day.addingTimeInterval(86_400), title: "Coffee", category: "Dining", amount: Decimal(string: "4.5")!, isExpense: true, note: ""),
            .init(date: day, title: "Paycheck", category: "", amount: 1000, isExpense: false, note: ""),
        ])
        let lines = csv.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines[0], "date,title,category,type,amount,note")
        XCTAssertTrue(lines[1].contains("Paycheck,,income,1000,"))
        XCTAssertTrue(lines[2].contains("Coffee,Dining,expense,-4.5,"))
    }

    func testEscaping() {
        XCTAssertEqual(CSVExporter.escape("plain"), "plain")
        XCTAssertEqual(CSVExporter.escape("a,b"), "\"a,b\"")
        XCTAssertEqual(CSVExporter.escape("say \"hi\""), "\"say \"\"hi\"\"\"")
        XCTAssertEqual(CSVExporter.escape("=SUM(A1:A9)"), "'=SUM(A1:A9)") // formula injection
    }
}

@MainActor
final class SampleDataTests: XCTestCase {
    func testDefaultCategoriesAreOnlyInsertedOnce() throws {
        let container = try ModelContainer(for: LedgerEntry.self, BudgetCategory.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        SampleData.ensureDefaultCategories(in: container.mainContext)
        SampleData.ensureDefaultCategories(in: container.mainContext)
        let count = try container.mainContext.fetchCount(FetchDescriptor<BudgetCategory>())
        XCTAssertEqual(count, BudgetCategory.defaults.count)
    }

    func testDemoDataProducesAPositiveMonth() throws {
        let container = try ModelContainer(for: LedgerEntry.self, BudgetCategory.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .current
        let midMonth = utc.date(from: DateComponents(year: 2027, month: 3, day: 28, hour: 12))!
        SampleData.insertDemoTransactions(into: container.mainContext, now: midMonth)

        let entries = try container.mainContext.fetch(FetchDescriptor<LedgerEntry>()).map(\.entry)
        let march = BudgetMath.summary(BudgetMath.entries(entries, in: BudgetMath.month(containing: midMonth)))
        XCTAssertEqual(march.income, 2900)
        XCTAssertGreaterThan(march.spent, 1000)
        XCTAssertGreaterThan(march.net, 0)
    }
}
