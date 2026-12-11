import XCTest
@testable import Spendwise

final class BudgetMathTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    func dec(_ s: String) -> Decimal { Decimal(string: s, locale: Locale(identifier: "en_US_POSIX"))! }

    func expense(_ amount: String, _ category: String?, _ day: Int, month: Int = 3) -> Entry {
        Entry(amount: dec(amount), isExpense: true, date: date(2027, month, day), category: category)
    }

    func testSummaryKeepsCentsExact() {
        // 0.1 + 0.2 is the classic floating point trap; Decimal must give exactly 0.3.
        let s = BudgetMath.summary([expense("0.10", "Dining", 1), expense("0.20", "Dining", 2)])
        XCTAssertEqual(s.spent, dec("0.30"))
    }

    func testSummaryIncomeNetAndSavingsRate() {
        let entries = [
            Entry(amount: 2000, isExpense: false, date: date(2027, 3, 1), category: nil),
            expense("500", "Rent", 1),
            expense("250", "Groceries", 5),
        ]
        let s = BudgetMath.summary(entries)
        XCTAssertEqual(s.income, 2000)
        XCTAssertEqual(s.spent, 750)
        XCTAssertEqual(s.net, 1250)
        XCTAssertEqual(s.savingsRate!, 0.625, accuracy: 0.0001)
        XCTAssertNil(BudgetMath.summary([expense("5", nil, 1)]).savingsRate)
    }

    func testMonthFilteringIsHalfOpen() {
        let march = BudgetMath.month(containing: date(2027, 3, 15), calendar: calendar)
        let entries = [
            expense("1", nil, 1),                                                         // Mar 1
            Entry(amount: 1, isExpense: true, date: date(2027, 4, 1, hour: 0), category: nil), // Apr 1 00:00
            Entry(amount: 1, isExpense: true, date: date(2027, 2, 28, hour: 23), category: nil),
        ]
        XCTAssertEqual(BudgetMath.entries(entries, in: march).count, 1)
    }

    func testByCategorySortsAndComputesShares() {
        let breakdown = BudgetMath.byCategory([
            expense("30", "Dining", 1),
            expense("60", "Groceries", 2),
            expense("10", nil, 3),
            Entry(amount: 999, isExpense: false, date: date(2027, 3, 4), category: "Salary"), // income ignored
        ])
        XCTAssertEqual(breakdown.map(\.category), ["Groceries", "Dining", "Other"])
        XCTAssertEqual(breakdown.map(\.share).reduce(0, +), 1, accuracy: 0.0001)
        XCTAssertEqual(breakdown.first?.share ?? 0, 0.6, accuracy: 0.0001)
        XCTAssertTrue(BudgetMath.byCategory([]).isEmpty)
    }

    func testBudgetStatusProjectsFromPace() {
        let day10 = date(2027, 4, 10) // April has 30 days
        // $300 by day 10 -> $900 projected.
        XCTAssertEqual(BudgetMath.status(spent: 300, budget: 1000, on: day10, calendar: calendar), .onTrack)
        XCTAssertEqual(BudgetMath.status(spent: 300, budget: 800, on: day10, calendar: calendar), .atRisk(projected: 900))
        XCTAssertEqual(BudgetMath.status(spent: 850, budget: 800, on: day10, calendar: calendar), .over(by: 50))
    }

    func testBudgetStatusOnFirstDayDoesNotDivideByZero() {
        let status = BudgetMath.status(spent: 10, budget: 100, on: date(2027, 4, 1, hour: 0), calendar: calendar)
        XCTAssertEqual(status, .atRisk(projected: 300))
    }

    func testDailySpendingFillsEmptyDays() {
        let march = BudgetMath.month(containing: date(2027, 3, 1), calendar: calendar)
        let points = BudgetMath.dailySpending(
            [expense("5", nil, 2), expense("7", nil, 2), expense("3", nil, 4)],
            month: march,
            through: date(2027, 3, 5),
            calendar: calendar
        )
        XCTAssertEqual(points.map(\.total), [0, 12, 0, 3, 0])
    }

    func testMonthOverMonthChange() {
        XCTAssertEqual(BudgetMath.monthOverMonthChange(current: 80, previous: 100)!, -0.2, accuracy: 0.0001)
        XCTAssertEqual(BudgetMath.monthOverMonthChange(current: 150, previous: 100)!, 0.5, accuracy: 0.0001)
        XCTAssertNil(BudgetMath.monthOverMonthChange(current: 50, previous: 0))
    }
}
