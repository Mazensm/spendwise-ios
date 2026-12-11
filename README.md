<img src="Spendwise/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="96" align="right" alt="Spendwise icon" />

# Spendwise

[![iOS CI](https://github.com/Mazensm/spendwise-ios/actions/workflows/ci.yml/badge.svg)](https://github.com/Mazensm/spendwise-ios/actions/workflows/ci.yml)
![Swift](https://img.shields.io/badge/Swift-5.10-orange)
![iOS](https://img.shields.io/badge/iOS-17%2B-blue)
![Privacy](https://img.shields.io/badge/data-on_device_only-success)

A privacy-first budgeting app for iPhone. Log what you spend and earn, set monthly budgets per category, and see where your money goes. Everything stays on your device, and the app can lock behind Face ID.

I work on a banking app during my internships, and I wanted my own project that deals with the same things a real finance app has to get right: exact money math, privacy, and clear numbers.

## Features

* **Overview**: interactive donut chart by category (tap a slice), daily spending chart, income, net and savings rate, and a comparison against last month
* **Budgets** that forecast: each category shows how much is left and, based on your pace so far, warns you *before* you go over ("On pace for $420")
* **Activity feed** grouped by day, with search across title, category and notes, swipe to delete, tap to edit
* **Face ID / Touch ID lock** that re-locks when you leave the app and blurs the app switcher snapshot. Turning it on requires authenticating first
* **CSV export** through the share sheet, safe to open in Excel or Sheets
* **Multi-currency display** and locale aware amount entry (`1,200.50` and `1.200,50` both work)
* Demo data in one tap, SwiftUI previews for every screen

## Engineering notes

* **Money is `Decimal`, never `Double`.** There's a test that `0.10 + 0.20` equals exactly `0.30`. Float rounding errors in a finance app are bugs, not cosmetics.
* **Budget forecasting** projects month-end spend from the daily pace (`spent / dayOfMonth × daysInMonth`) and classifies each budget as on track, at risk, or over.
* **Pure domain layer.** `BudgetMath` and `CSVExporter` take plain value types, so all the math is unit tested with a fixed UTC calendar and no database or UI.
* **CSV formula injection** is handled: cells starting with `=`, `+`, `-` or `@` are prefixed so a spreadsheet won't execute them.
* **Privacy by design**: no network calls, no analytics, no accounts. `LocalAuthentication` with passcode fallback, and the content is hidden whenever the scene isn't active.

```
Spendwise/
├── App/          SpendwiseApp, RootView (tabs, lock overlay, scene phase handling)
├── Domain/       BudgetMath (summaries, categories, forecasting, daily series), CSVExporter
├── Models/       SwiftData @Model LedgerEntry and BudgetCategory, demo data
├── Security/     AppLock (@Observable, LocalAuthentication) + LockScreen
├── Utilities/    Money formatting/parsing, Color hex
└── Views/        Overview, Activity, EntryEditor, Budgets, Settings
SpendwiseTests/   XCTest: 15 tests for math, parsing, CSV and SwiftData seeding
```

## Run it

Requires Xcode 16+ and iOS 17+.

```bash
git clone https://github.com/Mazensm/spendwise-ios.git
open spendwise-ios/Spendwise.xcodeproj
```

Run on a simulator with ⌘R, then go to **Settings → Load demo data**. Run tests with ⌘U. To try Face ID in the simulator use **Features → Face ID → Enrolled**, then **Matching Face**.

CI builds the app and runs the test suite on every push using GitHub's macOS runners.

## Roadmap

* Recurring transactions
* Home screen widget showing budget left this month
* CSV import from bank exports
* iCloud sync with CloudKit

## License

MIT
