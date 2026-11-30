//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2020 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

#if canImport(FoundationEssentials)
import FoundationEssentials
#endif

internal import _FoundationICU

#if !FOUNDATION_FRAMEWORK

// MARK: Date.ComponentsFormatStyle

extension Date {

    /// Formats a date range as the calendar components between its bounds,
    /// such as "1 hour, 1 minute, 1 second" in English.
    @available(macOS 12.0, iOS 15.0, tvOS 15.0, watchOS 8.0, *)
    public struct ComponentsFormatStyle : Codable, Hashable, Sendable {
        public struct Field : Codable, Hashable, Sendable {
            enum Option : Int, Codable, Hashable, CaseIterable, Comparable {
                case year
                case month
                case week
                case day
                case hour
                case minute
                case second

                var component: Calendar.Component {
                    switch self {
                    case .year:
                        return .year
                    case .month:
                        return .month
                    case .week:
                        return .weekOfMonth
                    case .day:
                        return .day
                    case .hour:
                        return .hour
                    case .minute:
                        return .minute
                    case .second:
                        return .second
                    }
                }

                init?(component: Calendar.Component) {
                    switch component {
                    case .year:
                        self = .year
                    case .month:
                        self = .month
                    case .weekOfYear, .weekOfMonth:
                        self = .week
                    case .day:
                        self = .day
                    case .hour:
                        self = .hour
                    case .minute:
                        self = .minute
                    case .second:
                        self = .second
                    default:
                        return nil
                    }
                }

                static func <(lhs: Self, rhs: Self) -> Bool {
                    lhs.rawValue > rhs.rawValue
                }

                var timeUnitField: UATimeUnitField {
                    switch self {
                    case .year:
                        return UATIMEUNITFIELD_YEAR
                    case .month:
                        return UATIMEUNITFIELD_MONTH
                    case .week:
                        return UATIMEUNITFIELD_WEEK
                    case .day:
                        return UATIMEUNITFIELD_DAY
                    case .hour:
                        return UATIMEUNITFIELD_HOUR
                    case .minute:
                        return UATIMEUNITFIELD_MINUTE
                    case .second:
                        return UATIMEUNITFIELD_SECOND
                    }
                }

                /// Hours, minutes and seconds, which a positional style
                /// shows as a time such as "1:02:03".
                var isTime: Bool { rawValue >= Self.hour.rawValue }
            }

            var option: Option
            public static var year: Field { .init(option: .year) }
            public static var month: Field { .init(option: .month) }
            public static var week: Field { .init(option: .week) }
            public static var day: Field { .init(option: .day) }
            public static var hour: Field { .init(option: .hour) }
            public static var minute: Field { .init(option: .minute) }
            public static var second: Field { .init(option: .second) }
        }

        public struct Style : Codable, Hashable, Sendable {
            // The raw values are those Darwin archives.
            enum Option : Int, Codable, Hashable {
                case wide = 0
                case narrow = 1
                case abbreviated = 2
                case condensedAbbreviated = 3
                case spellOut = 4
                // `timeDuration`'s: "1:02:03".
                case positional = 5
            }

            var option: Option

            /// "1 hour, 1 minute, 1 second"
            public static var wide: Self { .init(option: .wide) }
            /// "1 hr, 1 min, 1 sec"
            public static var abbreviated: Self { .init(option: .abbreviated) }
            /// "1hr 1min 1sec"
            public static var condensedAbbreviated: Self { .init(option: .condensedAbbreviated) }
            /// "1h 1m 1s"
            public static var narrow: Self { .init(option: .narrow) }
            /// "one hour, one minute, one second"
            public static var spellOut: Self { .init(option: .spellOut) }

            var timeUnitStyle: UATimeUnitStyle {
                switch option {
                case .wide, .spellOut:
                    return UATIMEUNITSTYLE_FULL
                case .abbreviated:
                    return UATIMEUNITSTYLE_ABBREVIATED
                case .condensedAbbreviated:
                    return UATIMEUNITSTYLE_SHORTER
                case .narrow, .positional:
                    return UATIMEUNITSTYLE_NARROW
                }
            }
        }

        public var style: Style
        public var fields: Set<Field>?
        public var calendar: Calendar
        public var locale: Locale

        var _isPositive: Bool = true

        /// Whether the components are shown as a positive duration; when
        /// `false`, the first of them has a minus sign.
        @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
        public var isPositive: Bool {
            get { _isPositive }
            set { _isPositive = newValue }
        }

        public init(style: Style, locale: Locale = .autoupdatingCurrent, calendar: Calendar = .autoupdatingCurrent, fields: Set<Field>? = nil) {
            self.style = style
            self.locale = locale
            self.calendar = calendar
            self.fields = fields
        }

        public func calendar(_ calendar: Calendar) -> Self {
            var new = self
            new.calendar = calendar
            return new
        }

        public func locale(_ locale: Locale) -> Self {
            var new = self
            new.locale = locale
            return new
        }

        // MARK: Coding

        private enum CodingKeys : String, CodingKey {
            case style
            case fields
            case calendar
            case locale
            case isPositive
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            style = try container.decode(Style.self, forKey: .style)
            fields = try container.decodeIfPresent(Set<Field>.self, forKey: .fields)
            calendar = try container.decode(Calendar.self, forKey: .calendar)
            locale = try container.decode(Locale.self, forKey: .locale)
            _isPositive = try container.decodeIfPresent(Bool.self, forKey: .isPositive) ?? true
        }

        public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(style, forKey: .style)
            try container.encodeIfPresent(fields, forKey: .fields)
            try container.encode(calendar, forKey: .calendar)
            try container.encode(locale, forKey: .locale)
            try container.encode(_isPositive, forKey: .isPositive)
        }

        // MARK: Formatting

        /// The fields shown, largest first. Without fields, or with none, a
        /// positional style shows hours, minutes and seconds, and the others
        /// every field.
        var _options: [Field.Option] {
            if let fields, !fields.isEmpty {
                return fields.map(\.option).sorted { $0.rawValue < $1.rawValue }
            }
            if style.option == .positional {
                return [.hour, .minute, .second]
            }
            return Field.Option.allCases
        }

        /// Each field's value between the range's bounds, as the calendar
        /// counts them, the smaller fields taking what the larger leave.
        func _values(_ range: Range<Date>, options: [Field.Option]) -> [Int] {
            let components = calendar.dateComponents(Set(options.map(\.component)), from: range.lowerBound, to: range.upperBound)
            return options.map { abs(components.value(for: $0.component) ?? 0) }
        }

        public func format(_ v: Range<Date>) -> String {
            let options = _options
            let values = _values(v, options: options)
            if style.option == .positional, let positional = _formatPositionally(options: options, values: values) {
                return positional
            }

            // The nonzero fields, or the smallest field at zero.
            var shown = zip(options, values).filter { $0.1 != 0 }
            if shown.isEmpty {
                shown = [(options.last!, 0)]
            }
            let unitsStyle = style.option == .positional ? Style.narrow : style
            let formatter = _TimeUnitFormatter.formatter(locale: locale, style: unitsStyle)
            let parts = shown.enumerated().map { (index, field) in
                // Only the first field is signed, and zero never is.
                let value = (index == 0 && !_isPositive && field.1 != 0) ? -Double(field.1) : Double(field.1)
                return formatter?.format(value, field: field.0) ?? "\(field.1)"
            }
            return _TimeUnitFormatter.list(parts, locale: locale, style: unitsStyle)
        }

        /// The fields as a time, "1:02:03", after the larger fields in
        /// narrow units: "1d 1:02". Leading zero fields are dropped. Nil when
        /// the fields skip one in between, which makes positions ambiguous.
        func _formatPositionally(options: [Field.Option], values: [Int]) -> String? {
            for (larger, smaller) in zip(options, options.dropFirst()) where smaller.rawValue != larger.rawValue + 1 {
                return nil
            }
            let first = values.firstIndex { $0 != 0 } ?? (options.count - 1)
            let shown = Array(zip(options, values))[first...]
            // Only the first field shown is signed, and zero never is.
            var signed = !_isPositive && values.contains { $0 != 0 }

            var parts = [String]()
            let units = _TimeUnitFormatter.formatter(locale: locale, style: .narrow)
            for (option, value) in shown where !option.isTime {
                let number = signed ? -Double(value) : Double(value)
                signed = false
                parts.append(units?.format(number, field: option) ?? "\(value)")
            }

            let time = shown.filter { $0.0.isTime }
            if !time.isEmpty {
                let number = { (value: Int, digits: Int) -> String in
                    let numberStyle = IntegerFormatStyle<Int>(locale: locale).grouping(.never).precision(.integerLength(digits...))
                    let text = numberStyle.format(signed ? -value : value)
                    signed = false
                    return text
                }
                if time.count == 1 {
                    parts.append(number(time[0].1, 1))
                } else {
                    let kind: UATimeUnitTimePattern
                    switch (time.first!.0, time.last!.0) {
                    case (.hour, .minute):
                        kind = UATIMEUNITTIMEPAT_HM
                    case (.minute, .second):
                        kind = UATIMEUNITTIMEPAT_MS
                    default:
                        kind = UATIMEUNITTIMEPAT_HMS
                    }
                    let pattern = _TimeUnitFormatter.timePattern(kind, locale: locale)
                    var values = [Character: Int]()
                    for (option, value) in time {
                        values[option == .hour ? "h" : option == .minute ? "m" : "s"] = value
                    }
                    parts.append(Self._fill(pattern, values: values, number: number))
                }
            }
            return _TimeUnitFormatter.list(parts, locale: locale, style: .narrow)
        }

        /// A time pattern such as "h:mm:ss" with its fields' values, each
        /// with at least as many digits as the pattern's letters.
        static func _fill(_ pattern: String, values: [Character: Int], number: (Int, Int) -> String) -> String {
            var result = ""
            var characters = pattern[...]
            var quoted = false
            while let character = characters.first {
                if character == "'" {
                    characters = characters.dropFirst()
                    if characters.first == "'" {
                        result.append("'")
                        characters = characters.dropFirst()
                    } else {
                        quoted.toggle()
                    }
                    continue
                }
                let letter: Character = character == "H" || character == "k" || character == "K" ? "h" : character
                if !quoted, let value = values[letter] {
                    let run = characters.prefix { $0 == character }
                    result += number(value, run.count)
                    characters = characters.dropFirst(run.count)
                } else {
                    result.append(character)
                    characters = characters.dropFirst()
                }
            }
            return result
        }
    }
}

@available(macOS 12.0, iOS 15.0, tvOS 15.0, watchOS 8.0, *)
extension Date.ComponentsFormatStyle : FormatStyle {}

@available(macOS 12.0, iOS 15.0, tvOS 15.0, watchOS 8.0, *)
extension FormatStyle where Self == Date.ComponentsFormatStyle {
    public static func components(style: Date.ComponentsFormatStyle.Style, fields: Set<Date.ComponentsFormatStyle.Field>? = nil) -> Self {
        .init(style: style, fields: fields)
    }

    /// Hours, minutes and seconds as a time, such as "1:02:03".
    public static var timeDuration: Date.ComponentsFormatStyle {
        .init(style: .init(option: .positional))
    }
}

// MARK: DiscreteFormatStyle Conformance

@available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
extension Date.ComponentsFormatStyle : DiscreteFormatStyle {
    /// The smallest field's unit, and how many of it the range spans.
    private func _smallest(_ input: Range<Date>) -> (component: Calendar.Component, count: Int) {
        let component = _options.last!.component
        let count = calendar.dateComponents([component], from: input.lowerBound, to: input.upperBound).value(for: component) ?? 0
        return (component, count)
    }

    public func discreteInput(before input: Range<Date>) -> Range<Date>? {
        let (component, count) = _smallest(input)
        guard count > 0, let bound = calendar.date(byAdding: component, value: count, to: input.lowerBound) else {
            return nil
        }
        let upper = Date(udate: bound.udate.nextDown)
        return upper >= input.lowerBound ? input.lowerBound..<upper : nil
    }

    public func discreteInput(after input: Range<Date>) -> Range<Date>? {
        let (component, count) = _smallest(input)
        guard let bound = calendar.date(byAdding: component, value: count + 1, to: input.lowerBound) else {
            return nil
        }
        return input.lowerBound..<bound
    }

    private func _inaccuracy(_ input: Range<Date>) -> TimeInterval {
        let upper = input.upperBound, lower = input.lowerBound
        let conversionLoss = abs(upper.timeIntervalSince(upper.nextDown)) + abs(upper.timeIntervalSince(Date(udate: upper.udate.nextDown))) +
            abs(lower.timeIntervalSince(lower.nextDown)) + abs(lower.timeIntervalSince(Date(udate: lower.udate.nextDown)))
        return 4 * conversionLoss
    }

    public func input(before input: Range<Date>) -> Range<Date>? {
        let upper = input.upperBound - _inaccuracy(input)
        return upper < input.upperBound && upper >= input.lowerBound ? input.lowerBound..<upper : nil
    }

    public func input(after input: Range<Date>) -> Range<Date>? {
        let upper = input.upperBound + _inaccuracy(input)
        return upper > input.upperBound ? input.lowerBound..<upper : nil
    }
}

// MARK: ICU

/// ICU's time unit formatter, "1 hour", with its list and time patterns.
final class _TimeUnitFormatter : @unchecked Sendable {
    private struct Signature : Hashable {
        let localeIdentifier: String
        let style: Date.ComponentsFormatStyle.Style
    }

    private static let cache = FormatterCache<Signature, _TimeUnitFormatter?>()

    /// `Sendable` notes: `uatmufmt_format` is thread safe after initialization.
    private let uformatter: OpaquePointer

    private init?(signature: Signature) {
        var status = U_ZERO_ERROR
        // Spelled out numbers, "one hour", come of a spell-out number
        // format, which the time unit formatter takes ownership of.
        var numberFormat: UnsafeMutablePointer<UNumberFormat?>? = nil
        if signature.style.option == .spellOut {
            numberFormat = unum_open(UNUM_SPELLOUT, nil, 0, signature.localeIdentifier, nil, &status)
            if !status.isSuccess {
                numberFormat = nil
                status = U_ZERO_ERROR
            }
        }
        guard let result = uatmufmt_openWithNumberFormat(signature.localeIdentifier, signature.style.timeUnitStyle, numberFormat, &status), status.isSuccess else {
            return nil
        }
        uformatter = result
    }

    deinit {
        uatmufmt_close(uformatter)
    }

    static func formatter(locale: Locale, style: Date.ComponentsFormatStyle.Style) -> _TimeUnitFormatter? {
        let signature = Signature(localeIdentifier: locale.identifier, style: style)
        return cache.formatter(for: signature) {
            _TimeUnitFormatter(signature: signature)
        }
    }

    func format(_ value: Double, field: Date.ComponentsFormatStyle.Field.Option) -> String? {
        _withResizingUCharBuffer { buffer, size, status in
            uatmufmt_format(uformatter, value, field.timeUnitField, buffer, size, &status)
        }
    }

    static func timePattern(_ kind: UATimeUnitTimePattern, locale: Locale) -> String {
        _withResizingUCharBuffer { buffer, size, status in
            uatmufmt_getTimePattern(locale.identifier, kind, buffer, size, &status)
        } ?? (kind == UATIMEUNITTIMEPAT_HM ? "h:mm" : kind == UATIMEUNITTIMEPAT_MS ? "m:ss" : "h:mm:ss")
    }

    private static func listPattern(_ type: UATimeUnitListPattern, locale: Locale, style: Date.ComponentsFormatStyle.Style) -> String {
        _withResizingUCharBuffer { buffer, size, status in
            uatmufmt_getListPattern(locale.identifier, style.timeUnitStyle, type, buffer, size, &status)
        } ?? "{0}, {1}"
    }

    /// The parts joined by the locale's list pattern for the style's units,
    /// "1 hour, 1 minute, 1 second" or "1 jour, 1 heure et 1 minute".
    static func list(_ parts: [String], locale: Locale, style: Date.ComponentsFormatStyle.Style) -> String {
        switch parts.count {
        case 0:
            return ""
        case 1:
            return parts[0]
        case 2:
            return fill(listPattern(UATIMEUNITLISTPAT_TWO_ONLY, locale: locale, style: style), parts[0], parts[1])
        default:
            // "{0}, {1}" for the start, middle and end pieces: the end joins
            // the last two parts, and each piece before it a part and the rest.
            var result = fill(listPattern(UATIMEUNITLISTPAT_END_PIECE, locale: locale, style: style), parts[parts.count - 2], parts[parts.count - 1])
            let middle = listPattern(UATIMEUNITLISTPAT_MIDDLE_PIECE, locale: locale, style: style)
            for index in stride(from: parts.count - 3, to: 0, by: -1) {
                result = fill(middle, parts[index], result)
            }
            return fill(listPattern(UATIMEUNITLISTPAT_START_PIECE, locale: locale, style: style), parts[0], result)
        }
    }

    /// A pattern's "{0}" and "{1}" replaced in one pass, so the parts' own
    /// text is never taken for placeholders.
    private static func fill(_ pattern: String, _ first: String, _ second: String) -> String {
        var result = ""
        var rest = pattern[...]
        while let open = rest.firstIndex(of: "{") {
            result += rest[..<open]
            let after = rest[open...].dropFirst()
            if after.hasPrefix("0}") {
                result += first
                rest = after.dropFirst(2)
            } else if after.hasPrefix("1}") {
                result += second
                rest = after.dropFirst(2)
            } else {
                result.append("{")
                rest = after
            }
        }
        result += rest
        return result
    }
}

#endif // !FOUNDATION_FRAMEWORK
