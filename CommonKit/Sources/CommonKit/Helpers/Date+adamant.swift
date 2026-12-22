//
//  Date+humanizedString.swift
//  Adamant
//
//  Created by Anokhov Pavel on 07.06.2018.
//  Copyright © 2018 Adamant. All rights reserved.
//

import Foundation

extension Date {
    // MARK: - Constants
    public static let adamantNullDate = Date(timeIntervalSince1970: .zero)

    // MARK: - Humanized dates

    /// Returns readable date with time.
    public func humanizedDateTime(withWeekday: Bool = true) -> String {
        let formatter = defaultFormatter

        if calendar.isDate(self, equalTo: Date(), toGranularity: .year) {
            let dateString: String
            if calendar.isDateInToday(self) {
                dateString = String.localized("Chats.Date.Today")
            } else if calendar.isDateInYesterday(self) {
                dateString = String.localized("Chats.Date.Yesterday")
            } else if withWeekday && elapsed(.weekOfYear) < 1 {  // This week, show weekday, month and date
                dateString = Date.formatterWeekDayMonth.string(from: self)
            } else {  // This year, long ago: show month and date
                dateString = Date.formatterDayMonth.string(from: self)
            }

            formatter.dateStyle = .none
            formatter.timeStyle = .short

            return "\(dateString), \(formatter.string(from: self))"
        }

        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }

    public func humanizedDateTimeFull() -> String {
        let formatter = defaultFormatter
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }

    /// Returns readable day string. "Today, Yesterday, etc"
    public func humanizedDay(useTimeFormat: Bool) -> String {
        let dateString: String
        if calendar.isDateInToday(self) {
            if useTimeFormat {
                let formatter = defaultFormatter
                formatter.dateStyle = .none
                formatter.timeStyle = .short
                dateString = formatter.string(from: self)
            } else {
                dateString = String.localized("Chats.Date.Today")
            }
        } else if calendar.isDateInYesterday(self) {
            dateString = String.localized("Chats.Date.Yesterday")
        } else if elapsed(.weekOfYear) < 1 {  // This week, show weekday, month and date
            dateString = Date.formatterWeekDayMonth.string(from: self)
        } else if elapsed(.year) < 1 {  // This year, long ago: show month and date
            dateString = Date.formatterDayMonth.string(from: self)
        } else {  // Show full date
            let formatter = defaultFormatter
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            dateString = formatter.string(from: self)
        }

        return dateString
    }

    /// Returns readable time string. "Just now, minutes ago, 11:30, etc"
    /// - Returns: Readable string, and time when string will be expired and needs an update
    public func humanizedTime() -> (string: String, expireIn: TimeInterval?) {
        let timeString: String
        let expire: TimeInterval?

        let seconds = elapsed(.second)
        if seconds < 30 {
            timeString = String.localized("Chats.Date.JustNow")
            expire = TimeInterval(30 - seconds)
        } else if seconds < 90 {
            timeString = String.localized("Chats.Date.MinAgo")
            expire = TimeInterval(60 - (seconds % 60))
        } else if seconds < 5 * 60 {
            timeString = .adamant.dateChatList.minutes(seconds / 60)
            expire = TimeInterval(60 - (seconds % 60))
        } else {
            let formatter = defaultFormatter
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            timeString = formatter.string(from: self)

            expire = nil
        }

        return (timeString, expire)
    }
}

extension Date {
    // MARK: Formatters

    fileprivate static var formatterWeekDayMonth: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = String.locale()
        formatter.setLocalizedDateFormatFromTemplate("MMMMEEEEd")
        return formatter
    }

    fileprivate static var formatterDayMonth: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = String.locale()
        formatter.setLocalizedDateFormatFromTemplate("MMMMd")
        return formatter
    }

    fileprivate var defaultFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = String.locale()
        return formatter
    }

    // MARK: Helpers

    fileprivate var calendar: Calendar { .autoupdatingCurrent }

    /// - Returns: number of full units since this date, zero for dates in the future
    fileprivate func elapsed(_ unit: Calendar.Component) -> Int {
        max(.zero, calendar.dateComponents([unit], from: self, to: Date()).value(for: unit) ?? .zero)
    }
}

extension String.adamant {
    enum dateChatList {
        static func minutes(_ minutes: Int) -> String {
            .localizedPlural("Chats.Date.For.Minutes", comment: "Date chats: Duration in minutes if longer than one.", minutes)
        }
    }
}
