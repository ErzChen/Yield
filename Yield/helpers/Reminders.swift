import UserNotifications

struct Reminder {
    let date: Date
    let text: String
}

private func morning(_ date: Date, daysLater: Int = 0) -> Date {
    let calendar = Calendar.current
    let day = calendar.date(
        byAdding: .day,
        value: daysLater,
        to: date
    ) ?? date
    return calendar.date(
        bySettingHour: 9,
        minute: 0,
        second: 0,
        of: day
    ) ?? day
}

// MARK: Last year's find
private func lastYearReminders(_ finds: [Find]) -> [Reminder] {
    Dictionary(grouping: finds, by: \.speciesId).values.flatMap {
        group -> [Reminder] in
        
        let upcoming = group.compactMap {
            find -> Reminder? in
            
            guard let anniversary = Calendar.current.date(
                byAdding: .year,
                value: 1,
                to: find.day
            ) else {
                return nil
            }
            return Reminder(
                date: morning(anniversary, daysLater: -3),
                text: "This week last year you found \(find.speciesName) at one of your spots"
            )
        }
        .filter { $0.date > .now }
        .sorted { $0.date < $1.date }

        var kept: [Reminder] = []
        for reminder in upcoming {
            if let last = kept.last, reminder.date.timeIntervalSince(last.date) < 14 * 86_400 {
                continue
            }
            kept.append(reminder)
        }
        return kept
    }
}

// MARK: Season opening and not checked yet
private func seasonReminders(_ finds: [Find], _ checks: [Checked]) -> [Reminder] {
    let calendar = Calendar.current
    let thisYear = calendar.component(.year, from: .now)

    return Dictionary(grouping: finds, by: \.speciesId).flatMap {
        speciesId, group -> [Reminder] in

        guard
            let first = group.first,
            let window = timingWindow(speciesId: speciesId, finds: group),
            window.years >= 2,
            (window.end - window.start + 365) % 365 < 180
        else {
            return []
        }

        var reminders: [Reminder] = []
        for year in [thisYear - 1, thisYear, thisYear + 1] {
            guard let newYear = calendar.date(
                from: DateComponents(year: year, month: 1, day: 1)
            ) else {
                continue
            }
            let start = morning(newYear, daysLater: window.start - 1)

            reminders.append(Reminder(
                date: morning(start, daysLater: -7),
                text: "Your \(first.speciesName) window usually starts in 7 days"
            ))

            let from = calendar.startOfDay(for: morning(start, daysLater: -7))
            let looked = finds.contains {
                $0.speciesDomain == first.speciesDomain && $0.day >= from
            } || checks.contains {
                $0.domain == first.speciesDomain && $0.day >= from
            }
            let length = (window.end - window.start + 365) % 365

            if length >= 7 && !looked {
                reminders.append(Reminder(
                    date: morning(start, daysLater: length / 2),
                    text: "\(first.speciesName) season is about halfway and you haven't looked"
                ))
            }
        }
        return reminders
    }
}

// MARK: Monthly outlook and almanac
private func calendarReminders(_ finds: [Find], _ checks: [Checked]) -> [Reminder] {
    let calendar = Calendar.current
    var reminders: [Reminder] = []

    if let month = calendar.dateInterval(of: .month, for: .now)?.start {
        for offset in 1...3 {
            guard let first = calendar.date(
                byAdding: .month,
                value: offset,
                to: month
            ) else {
                continue
            }
            reminders.append(Reminder(
                date: morning(first),
                text: "See what to expect in \(first.formatted(.dateTime.month(.wide)))"
            ))
        }
    }

    let years = loggedYears(finds: finds, checks: checks)
    for year in years {
        if let january = calendar.date(
            from: DateComponents(
                year: year + 1,
                month: 1,
                day: 3
            )
        ) {
            reminders.append(Reminder(
                date: morning(january),
                text: "Your \(year) almanac is ready"
            ))
        }
    }
    return reminders
}

// MARK: Scheduling
enum Reminders {
    static let seasonKey = "seasonReminders"
    static let tripKey = "tripReminders"
    static let idleDelay: TimeInterval = 2 * 60 * 60

    private static let seasonIds = (0..<60).map { "season.\($0)" }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func scheduleSeason(finds: [Find], checks: [Checked]) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: seasonIds)

        guard UserDefaults.standard.object(forKey: seasonKey) as? Bool ?? true else {
            return
        }

        let all = lastYearReminders(finds)
            + seasonReminders(finds, checks)
            + calendarReminders(finds, checks)
        let soonest = all
            .filter { $0.date > .now }
            .sorted { $0.date < $1.date }

        for (id, reminder) in zip(seasonIds, soonest) {
            add(id, reminder)
        }
    }

    static func scheduleTrip(_ trip: (startedAt: Date, lastActive: Date)?) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(
                withIdentifiers: ["trip.idle", "trip.ended"]
            )

        let enabled = UserDefaults.standard.object(
            forKey: tripKey
        ) as? Bool ?? true
        
        guard let trip, enabled else {
            return
        }

        let end = min(
            trip.lastActive.addingTimeInterval(SpotStore.maxIdle),
            trip.startedAt.addingTimeInterval(SpotStore.maxTripLength)
        )
        let idle = trip.lastActive.addingTimeInterval(idleDelay)

        if idle < end {
            add(
                "trip.idle",
                Reminder(date: idle, text: "Still out? Your trip is recording")
            )
        }
        add(
            "trip.ended",
            Reminder(date: end, text: "Your trip was saved")
        )
    }

    private static func add(_ id: String, _ reminder: Reminder) {
        guard reminder.date > .now else {
            return
        }

        let content = UNMutableNotificationContent()
        content.body = reminder.text
        content.sound = .default

        let parts = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: reminder.date
        )
        
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: parts,
            repeats: false
        )
        
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(
                identifier: id,
                content: content,
                trigger: trigger
            ))
    }
}

extension SpotStore {
    func syncSeasonReminders() {
        guard !Demo.isOn else {
            return
        }
        Reminders.scheduleSeason(finds: finds, checks: checks)
    }

    func syncTripReminders() {
        guard !Demo.isOn else {
            return
        }
        Reminders.scheduleTrip(activeTrip.map {
            ($0.startedAt, lastActive($0))
        })
    }
}
