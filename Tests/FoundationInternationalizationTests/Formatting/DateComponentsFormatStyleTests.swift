//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

import Testing

#if canImport(FoundationInternationalization)
@testable import FoundationEssentials
@testable import FoundationInternationalization
#elseif FOUNDATION_FRAMEWORK
@testable import Foundation
#endif

// The expected strings are what Darwin's Foundation formats.
@Suite("Date.ComponentsFormatStyle")
private struct DateComponentsFormatStyleTests {

    let enUS = Locale(identifier: "en_US")
    let calendar: Calendar
    let base = Date(timeIntervalSinceReferenceDate: 0)

    init() {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        calendar = c
    }

    func range(_ seconds: TimeInterval, from start: Date? = nil) -> Range<Date> {
        let start = start ?? base
        return start..<start.addingTimeInterval(seconds)
    }

    func style(_ style: Date.ComponentsFormatStyle.Style, fields: Set<Date.ComponentsFormatStyle.Field>? = nil, locale: Locale? = nil) -> Date.ComponentsFormatStyle {
        Date.ComponentsFormatStyle(style: style, locale: locale ?? enUS, calendar: calendar, fields: fields)
    }

    static let spans: [TimeInterval] = [0, 1, 59, 61, 3600, 3661, 86400, 90061, 604805, 3456000, 34563723, 0.4, 1.6]

    @Test func styles() {
        let expected: [(Date.ComponentsFormatStyle.Style, [String])] = [
            (.wide, ["0 seconds", "1 second", "59 seconds", "1 minute, 1 second", "1 hour", "1 hour, 1 minute, 1 second", "1 day", "1 day, 1 hour, 1 minute, 1 second", "1 week, 5 seconds", "1 month, 1 week, 2 days", "1 year, 1 month, 4 days, 1 hour, 2 minutes, 3 seconds", "0 seconds", "1 second"]),
            (.abbreviated, ["0 sec", "1 sec", "59 sec", "1 min, 1 sec", "1 hr", "1 hr, 1 min, 1 sec", "1 day", "1 day, 1 hr, 1 min, 1 sec", "1 wk, 5 sec", "1 mth, 1 wk, 2 days", "1 yr, 1 mth, 4 days, 1 hr, 2 min, 3 sec", "0 sec", "1 sec"]),
            (.condensedAbbreviated, ["0sec", "1sec", "59sec", "1min 1sec", "1hr", "1hr 1min 1sec", "1day", "1day 1hr 1min 1sec", "1wk 5sec", "1mth 1wk 2days", "1yr 1mth 4days 1hr 2min 3sec", "0sec", "1sec"]),
            (.narrow, ["0s", "1s", "59s", "1m 1s", "1h", "1h 1m 1s", "1d", "1d 1h 1m 1s", "1w 5s", "1mo 1w 2d", "1y 1mo 4d 1h 2m 3s", "0s", "1s"]),
            (.spellOut, ["zero seconds", "one second", "fifty-nine seconds", "one minute, one second", "one hour", "one hour, one minute, one second", "one day", "one day, one hour, one minute, one second", "one week, five seconds", "one month, one week, two days", "one year, one month, four days, one hour, two minutes, three seconds", "zero seconds", "one second"]),
        ]
        for (s, strings) in expected {
            #expect(Self.spans.map { style(s).format(range($0)) } == strings)
        }
    }

    @Test func fields() {
        let spans: [TimeInterval] = [0, 59, 3661, 90061, 3456000]
        let expected: [(Set<Date.ComponentsFormatStyle.Field>, [String])] = [
            ([.hour], ["0 hours", "0 hours", "1 hour", "25 hours", "960 hours"]),
            ([.hour, .minute], ["0 minutes", "0 minutes", "1 hour, 1 minute", "25 hours, 1 minute", "960 hours"]),
            ([.day, .second], ["0 seconds", "59 seconds", "3,661 seconds", "1 day, 3,661 seconds", "40 days"]),
            ([.week], ["0 weeks", "0 weeks", "0 weeks", "0 weeks", "5 weeks"]),
            ([.year, .month], ["0 months", "0 months", "0 months", "0 months", "1 month"]),
            ([.second], ["0 seconds", "59 seconds", "3,661 seconds", "90,061 seconds", "3,456,000 seconds"]),
        ]
        for (fields, strings) in expected {
            #expect(spans.map { style(.wide, fields: fields).format(range($0)) } == strings)
        }
        #expect(Date.ComponentsFormatStyle.components(style: .abbreviated, fields: [.minute, .second]).locale(enUS).calendar(calendar).format(range(3661)) == "61 min, 1 sec")
    }

    @Test func timeDuration() {
        let spans: [TimeInterval] = [0, 0.6, 5, 59, 60, 65, 600, 3599, 3600, 3605, 36000, 86400, 90061, 3456000]
        let latin = ["0", "0", "5", "59", "1:00", "1:05", "10:00", "59:59", "1:00:00", "1:00:05", "10:00:00", "24:00:00", "25:01:01", "960:00:00"]
        for identifier in ["en_US", "fr_FR", "de_DE", "ja_JP"] {
            let td = Date.ComponentsFormatStyle.timeDuration.locale(Locale(identifier: identifier)).calendar(calendar)
            #expect(spans.map { td.format(range($0)) } == latin, "\(identifier)")
        }
        let arabic = Date.ComponentsFormatStyle.timeDuration.locale(Locale(identifier: "ar_EG")).calendar(calendar)
        #expect(spans.map { arabic.format(range($0)) } == ["٠", "٠", "٥", "٥٩", "١:٠٠", "١:٠٥", "١٠:٠٠", "٥٩:٥٩", "١:٠٠:٠٠", "١:٠٠:٠٥", "١٠:٠٠:٠٠", "٢٤:٠٠:٠٠", "٢٥:٠١:٠١", "٩٦٠:٠٠:٠٠"])

        var td = Date.ComponentsFormatStyle.timeDuration.locale(enUS).calendar(calendar)
        #expect(td.fields == nil)
        td.fields = [.minute, .second]
        #expect(td.format(range(3661)) == "61:01")
        #expect(td.format(range(5)) == "5")
        td.fields = [.hour]
        #expect(td.format(range(3661)) == "1")
        #expect(td.format(range(5)) == "0")
        td.fields = [.day, .hour, .minute]
        #expect(td.format(range(90061)) == "1d 1:01")
        #expect(td.format(range(5)) == "0")
        #expect(td.format(range(86400)) == "1d 0:00")
        #expect(td.format(range(86460)) == "1d 0:01")
        td.fields = nil
        td.isPositive = false
        #expect(td.format(range(3661)) == "-1:01:01")
        #expect(td.format(range(5)) == "-5")
        #expect(td.format(range(0)) == "0")
    }

    @Test func negative() {
        var wide = style(.wide)
        #expect(wide.isPositive)
        wide.isPositive = false
        #expect(wide.format(range(3661)) == "-1 hour, 1 minute, 1 second")
        #expect(wide.format(range(0)) == "0 seconds")
        var narrow = style(.narrow)
        narrow.isPositive = false
        #expect(narrow.format(range(61)) == "-1m 1s")
        #expect(narrow.format(range(0.5)) == "0s")
    }

    @Test func locales() {
        #expect(style(.wide, locale: Locale(identifier: "fr_FR")).format(range(90061)) == "1\u{00A0}jour, 1\u{00A0}heure, 1 minute et 1\u{00A0}seconde")
        #expect(style(.narrow, locale: Locale(identifier: "fr_FR")).format(range(3661)) == "1h 1min 1s")
        #expect(style(.spellOut, locale: Locale(identifier: "de_DE")).format(range(3661)) == "eins Stunde, eins Minute und eins Sekunde")
    }

    @Test func coding() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let styles: [Date.ComponentsFormatStyle.Style] = [.wide, .abbreviated, .condensedAbbreviated, .narrow, .spellOut, Date.ComponentsFormatStyle.timeDuration.style]
        #expect(try styles.map { String(decoding: try encoder.encode($0), as: UTF8.self) } == ["{\"option\":0}", "{\"option\":2}", "{\"option\":3}", "{\"option\":1}", "{\"option\":4}", "{\"option\":5}"])
        let fields: [Date.ComponentsFormatStyle.Field] = [.year, .month, .week, .day, .hour, .minute, .second]
        #expect(try fields.map { String(decoding: try encoder.encode($0), as: UTF8.self) } == (0...6).map { "{\"option\":\($0)}" })

        var original = style(.narrow, fields: [.hour])
        original.isPositive = false
        let decoded = try JSONDecoder().decode(Date.ComponentsFormatStyle.self, from: try encoder.encode(original))
        #expect(decoded == original)
        #expect(!decoded.isPositive)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(Date.ComponentsFormatStyle.Style.self, from: Data("{\"option\":9}".utf8))
        }
    }

    func bounds(_ r: Range<Date>?) -> [TimeInterval]? {
        r.map { [$0.lowerBound.timeIntervalSinceReferenceDate, $0.upperBound.timeIntervalSinceReferenceDate] }
    }

    @Test func discreteInputs() {
        let wide = style(.wide)
        #expect(bounds(wide.discreteInput(before: range(0))) == nil)
        #expect(bounds(wide.discreteInput(after: range(0))) == [0, 1])
        #expect(bounds(wide.discreteInput(before: range(0.5))) == nil)
        #expect(bounds(wide.discreteInput(after: range(0.5))) == [0, 1])
        #expect(bounds(wide.discreteInput(before: range(59.5))) == [0, 58.99999988079071])
        #expect(bounds(wide.discreteInput(after: range(59.5))) == [0, 60])
        #expect(bounds(wide.discreteInput(before: range(61))) == [0, 60.99999988079071])
        #expect(bounds(wide.discreteInput(after: range(61))) == [0, 62])
        #expect(bounds(wide.discreteInput(before: range(90061))) == [0, 90060.99999988079])
        #expect(bounds(wide.discreteInput(after: range(90061))) == [0, 90062])

        #expect(bounds(wide.input(before: range(0))) == nil)
        #expect(bounds(wide.input(after: range(0))) == [0, 9.5367431640625e-07])
        #expect(bounds(wide.input(before: range(0.5))) == [0, 0.49999904632568337])
        #expect(bounds(wide.input(after: range(0.5))) == [0, 0.5000009536743166])
        #expect(bounds(wide.input(before: range(61))) == [0, 60.999999046325655])
        #expect(bounds(wide.input(after: range(61))) == [0, 61.000000953674345])

        let hours = style(.wide, fields: [.hour])
        #expect(bounds(hours.discreteInput(before: range(0))) == nil)
        #expect(bounds(hours.discreteInput(after: range(0))) == [0, 3600])
        #expect(bounds(hours.discreteInput(before: range(3661))) == [0, 3599.9999998807907])
        #expect(bounds(hours.discreteInput(after: range(3661))) == [0, 7200])

        let months = style(.wide, fields: [.year, .month])
        #expect(bounds(months.discreteInput(before: range(3456000))) == [0, 2678399.999999881])
        #expect(bounds(months.discreteInput(after: range(3456000))) == [0, 5097600])
        #expect(bounds(style(.wide, fields: [.week]).discreteInput(after: range(864000))) == [0, 1209600])
        #expect(bounds(Date.ComponentsFormatStyle.timeDuration.calendar(calendar).discreteInput(after: range(65)))?.last == 66)

        let late = Date(timeIntervalSinceReferenceDate: 7.8e8)
        #expect(bounds(wide.discreteInput(before: range(61, from: late))) == [7.8e8, 780000060.9999998])
        #expect(bounds(wide.input(before: range(61, from: late))) == [7.8e8, 780000060.9999971])
        #expect(bounds(wide.input(after: range(61, from: late))) == [7.8e8, 780000061.0000029])
        #expect(bounds(wide.discreteInput(before: range(0, from: late))) == nil)
        #expect(bounds(wide.input(before: range(0, from: late))) == nil)
    }
}
