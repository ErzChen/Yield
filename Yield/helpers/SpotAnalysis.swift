import Foundation
import CoreLocation

// MARK: Spots
struct Reliability {
    static let minimumDays = 3
    static let halfLifeYears = 3.0
    
    let found: Int
    let total: Int
    let foundWeight: Double
    let totalWeight: Double
    
    var hasEnoughData: Bool {
        total >= Reliability.minimumDays
    }
    var score: Double {
        Double(foundWeight + 1) / Double(totalWeight + 2)
    }
    var interval: (low: Double, high: Double) {
        wilsonInterval(successes: foundWeight, trials: totalWeight)
    }
}

private func seasonYear(_ date: Date, origin: Int) -> Int {
    let calendar = Calendar.current
    let shifted = calendar.date(byAdding: .day, value: 1 - origin, to: date) ?? date
    return calendar.component(.year, from: shifted)
}

private func seasonRange(
    _ dates: [Date],
    dayNumber: (Date) -> Int
) -> (start: Int, end: Int, origin: Int, years: Set<Int>)? {
    let days = Set(dates.map(dayNumber)).sorted()
    guard let first = days.first, let last = days.last else {
        return nil
    }

    var origin = first
    var longest = first + 365 - last
    for (a, b) in zip(days, days.dropFirst()) where b - a > longest {
        longest = b - a
        origin = b
    }

    let seasons = Dictionary(grouping: dates) { seasonYear($0, origin: origin) }
    let offsets = seasons.values.map {
        group in
        
        group.map { (dayNumber($0) - origin + 365) % 365 }
    }
    guard
        let start = median(offsets.compactMap { $0.min() }),
        let end = median(offsets.compactMap { $0.max() })
    else {
        return nil
    }

    return (
        (start + origin - 1) % 365 + 1,
        (end + origin - 1) % 365 + 1,
        origin,
        Set(seasons.keys)
    )
}

struct TimingWindow {
    let start: Int
    let end: Int
    let years: Int
}

struct SpeciesReliability: Identifiable {
    let speciesId: Int
    let name: String
    let domain: String
    let reliability: Reliability
    let typicalAmount: Int?
    let timing: TimingWindow?
    
    var id: Int { speciesId }
}

func dayOfYear(_ date: Date) -> Int {
    return Calendar.current.ordinality(
        of: .day,
        in: .year,
        for: date
    ) ?? 1
}

func dayLabel(_ day: Int) -> String {
    let start = Calendar.current.date(from: DateComponents(year: 2025, month: 1, day: 1))!
    let date = Calendar.current.date(byAdding: .day, value: day - 1, to: start)!
    return date.formatted(.dateTime.month(.abbreviated).day())
}

func median(_ num: [Int]) -> Int? {
    guard !num.isEmpty else {
        return nil
    }
    return num.sorted()[num.count / 2]
}

func typicalAmount(
    speciesId: Int,
    finds: [Find]
) -> Int? {
    median(finds.filter { $0.speciesId == speciesId }.map(\.amount))
}

func timingWindow(
    speciesId: Int,
    finds: [Find]
) -> TimingWindow? {
    let dates = finds.filter { $0.speciesId == speciesId }.map(\.day)
    guard let range = seasonRange(dates, dayNumber: dayOfYear) else {
        return nil
    }
    return TimingWindow(start: range.start, end: range.end, years: range.years.count)
}

func wilsonInterval(
    successes: Double,
    trials: Double,
    zScore: Double = 1.96
) -> (low: Double, high: Double) {
    guard trials > 0 else {
        return (0, 1)
    }
    
    let probability = successes / trials
    let zSqrd = zScore * zScore
    let denominator = 1 + zSqrd / trials
    let center = (probability + zSqrd / (2 * trials)) / denominator
    let margin = zScore * sqrt(probability * (1 - probability) / trials + zSqrd / (4 * trials * trials)) / denominator
    
    return (max(0, center - margin), min (1, center + margin))
}

func recencyWeight(_ day: Date, today: Date = Demo.now) -> Double {
    let secondsPerYear = 365.25 * 24 * 60 * 60
    let age = max(today.timeIntervalSince(day) / secondsPerYear, 0)
    return pow(0.5, age / Reliability.halfLifeYears)
}

func reliability(
    speciesId: Int,
    domain: String,
    finds: [Find],
    checks: [Checked],
    phenology: [Int: Double]? = nil,
    minPhenology: Double = 0.2,
    window: TimingWindow? = nil,
    windowMargin: Int = 21
) -> Reliability {
    let foundDays = Set(finds.filter { $0.speciesId == speciesId }.map(\.day))
    let lookedDays = Set(finds.filter { $0.speciesDomain == domain }.map(\.day))
        .union(checks.filter { $0.domain == domain }.map(\.day))

    var found = 0, total = 0
    var foundWeight = 0.0, totalWeight = 0.0

    for day in lookedDays {
        let recency = recencyWeight(day)

        if foundDays.contains(day) {
            found += 1
            total += 1
            foundWeight += recency
            totalWeight += recency
            continue
        }

        var seasonal = 1.0
        if let phenology {
            seasonal = phenology[currentWeek(day)] ?? 0
        } else if let window, window.years >= 2 {
            let length = (window.end - window.start + 365) % 365
            let sinceStart = (dayOfYear(day) - window.start + windowMargin + 730) % 365
            seasonal = sinceStart <= length + 2 * windowMargin ? 1 : 0
        }

        if seasonal < minPhenology {
            continue
        }

        total += 1
        totalWeight += seasonal * recency
    }

    return Reliability(found: found, total: total,
                       foundWeight: foundWeight, totalWeight: totalWeight)
}

func speciesReliabilities(
    finds: [Find],
    checks: [Checked],
    phenology: [Int: [Int: Double]] = [:]
) -> [SpeciesReliability] {
    Dictionary(grouping: finds) { $0.speciesId }.compactMap { (speciesId, group) in
        guard let first = group.first else {
            return nil
        }
        let timing = timingWindow(speciesId: speciesId, finds: finds)
        let stats = reliability(
            speciesId: speciesId, domain: first.speciesDomain,
            finds: finds, checks: checks,
            phenology: phenology[speciesId], window: timing
        )
        return SpeciesReliability(
            speciesId: speciesId, name: first.speciesName, domain: first.speciesDomain,
            reliability: stats,
            typicalAmount: typicalAmount(speciesId: speciesId, finds: finds),
            timing: timing
        )
    }
    .sorted {
        first, second in
        
        if first.reliability.score != second.reliability.score {
            return first.reliability.score > second.reliability.score
        }
        if first.reliability.total != second.reliability.total {
            return first.reliability.total > second.reliability.total
        }
        return first.name < second.name
    }
}

func nearestSpots(
    _ spots: [Spot],
    to coordinate: CLLocationCoordinate2D,
    limit: Int = 3
) -> [Spot] {
    let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
    
    return Array(spots.sorted {
        here.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude)) < here.distance(from: CLLocation(latitude: $1.latitude, longitude: $1.longitude))
    }.prefix(limit))
}

// MARK: Insights
struct MonthCount: Identifiable {
    let month: Int
    let domain: String
    let days: Int
    
    var id: String { "\(month)-\(domain)" }
}

private struct FindDay: Hashable {
    let spotId: Int64
    let day: Date
    let domain: String
}

func findDaysByMonth(finds: [Find]) -> [MonthCount] {
    let findDays = Set(finds.map {
        FindDay(spotId: $0.spotId, day: $0.day, domain: $0.speciesDomain)
    })
    let daysByMonth = Dictionary(grouping: findDays) {
        Calendar.current.component(.month, from: $0.day)
    }
    var result: [MonthCount] = []
    for (month, days) in daysByMonth {
        for (domain, group) in Dictionary(grouping: days, by: \.domain) {
            result.append(MonthCount(month: month, domain: domain, days: group.count))
        }
    }
    return result
}

func monthLetter(_ month: Int) -> String {
    ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][month - 1]
}

// MARK: Heatmap
struct HeatCell {
    let found: Int
    let looked: Int

    var rate: Double { looked > 0 ? Double(found) / Double(looked) : 0 }
}

struct HeatRow: Identifiable {
    let speciesId: Int
    let name: String
    let domain: String
    let cells: [HeatCell]

    var id: Int { speciesId }
    var firstMonth: Int { cells.firstIndex { $0.found > 0 } ?? 12 }
}

private struct SpotDay: Hashable {
    let spotId: Int64
    let day: Date
}

func heatRows(finds: [Find], checks: [Checked]) -> [HeatRow] {
    let calendar = Calendar.current

    return Dictionary(grouping: finds, by: \.speciesId).compactMap {
        speciesId, group -> HeatRow? in
        
        guard let first = group.first else {
            return nil
        }
        let domain = first.speciesDomain
        let spotIds = Set(group.map(\.spotId))
        let foundDays = Set(group.map {
            SpotDay(spotId: $0.spotId, day: $0.day)
        })

        var lookedDays = Set(finds
            .filter {
                $0.speciesDomain == domain && spotIds.contains($0.spotId)
            }.map {
                SpotDay(spotId: $0.spotId, day: $0.day)
            }
        )
        lookedDays.formUnion(checks
            .filter {
                $0.domain == domain && spotIds.contains($0.spotId)
            }.map {
                SpotDay(spotId: $0.spotId, day: $0.day)
            }
        )

        let cells = (1...12).map { month in
            HeatCell(
                found: foundDays.filter {
                    calendar.component(.month, from: $0.day) == month
                }.count,
                looked: lookedDays.filter {
                    calendar.component(.month, from: $0.day) == month
                }.count
            )
        }
        return HeatRow(
            speciesId: speciesId,
            name: first.speciesName,
            domain: domain,
            cells: cells
        )
    }
    .sorted { ($0.firstMonth, $0.name) < ($1.firstMonth, $1.name) }
}

// MARK: Almanac
struct Outlook: Identifiable {
    let speciesId: Int
    let spotId: Int64
    let name: String
    let start: Int
    let end: Int
    let daysUntil: Int
    let foundYears: Int
    let lookedYears: Int
    let typicalAmount: Int?

    var id: String { "\(speciesId)-\(spotId)" }
}

struct SpeciesYear: Identifiable {
    let speciesId: Int
    let name: String
    let first: Date
    let last: Date
    let days: Int
    let total: Int
    let note: String?

    var id: Int { speciesId }
}

struct MonthLog: Identifiable {
    let month: Int
    let names: [String]

    var id: Int { month }
}

struct YearReview {
    let daysOut: Int
    let findDays: Int
    let spotCount: Int
    let species: [SpeciesYear]
    let months: [MonthLog]
    let missed: [SpeciesYear]
}

private struct SpotSpecies: Hashable {
    let speciesId: Int
    let spotId: Int64
}

private func yearOf(_ date: Date) -> Int {
    Calendar.current.component(.year, from: date)
}

func loggedYears(finds: [Find], checks: [Checked]) -> [Int] {
    let days = finds.map(\.day) + checks.map(\.day)
    return Set(days.map(yearOf)).sorted(by: >)
}

private func seasonDay(_ date: Date) -> Int {
    let calendar = Calendar.current
    let parts = calendar.dateComponents([.month, .day], from: date)
    let fixed = calendar.date(from: DateComponents(year: 2025, month: parts.month, day: parts.day))
    return dayOfYear(fixed ?? date)
}

func outlook(
    finds: [Find],
    checks: [Checked],
    today: Date = Demo.now,
    horizon: Int = 60
) -> [Outlook] {
    let now = seasonDay(today)

    let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: today) ?? today
    let past = finds.filter { $0.day < cutoff }
    let groups = Dictionary(grouping: past) {
        SpotSpecies(speciesId: $0.speciesId, spotId: $0.spotId)
    }
    
    let items: [Outlook] = groups.compactMap {
        key, group -> Outlook? in
        
        guard
            let first = group.first,
            let range = seasonRange(group.map(\.day), dayNumber: seasonDay)
        else {
            return nil
        }
        let start = range.start
        let end = range.end
        let length = (end - start + 365) % 365

        let sinceOpening = (now - (start - 7) + 730) % 365
        let isActive = sinceOpening <= length + 14
        let daysUntil = isActive ? 0 : (start - now + 365) % 365
        guard daysUntil <= horizon else {
            return nil
        }

        let lookedDays = past.filter {
            $0.spotId == key.spotId
            && $0.speciesDomain == first.speciesDomain
        }.map(\.day) + checks.filter {
            $0.spotId == key.spotId
            && $0.domain == first.speciesDomain
            && $0.day < cutoff
        }.map(\.day)
        
        let inWindow = lookedDays.filter {
            (seasonDay($0) - start + 14 + 730) % 365 <= length + 28
        }

        let lookedYears = Set(inWindow.map { seasonYear($0, origin: range.origin) })
            .union(range.years)

        return Outlook(
            speciesId: key.speciesId,
            spotId: key.spotId,
            name: first.speciesName,
            start: start,
            end: end,
            daysUntil: daysUntil,
            foundYears: range.years.count,
            lookedYears: lookedYears.count,
            typicalAmount: median(group.map(\.amount))
        )
    }

    return items.sorted {
        if $0.daysUntil != $1.daysUntil { return $0.daysUntil < $1.daysUntil }
        if $0.foundYears != $1.foundYears { return $0.foundYears > $1.foundYears }
        return $0.name < $1.name
    }
}

private func speciesYears(
    _ finds: [Find],
    previous: [Find],
    year: Int
) -> [SpeciesYear] {
    Dictionary(grouping: finds, by: \.speciesId).compactMap { speciesId, group -> SpeciesYear? in
        let days = group.map(\.day).sorted()
        guard let name = group.first?.speciesName, let first = days.first, let last = days.last else {
            return nil
        }

        var note: String?
        if let before = previous.filter({ $0.speciesId == speciesId }).map(\.day).min() {
            let shift = seasonDay(first) - seasonDay(before)
            let unit = abs(shift) == 1 ? "day" : "days"
            note = shift == 0
                ? "First find on the same date as \(year - 1)"
                : "First find \(abs(shift)) \(unit) \(shift < 0 ? "earlier" : "later") than \(year - 1)"
        }

        return SpeciesYear(
            speciesId: speciesId, name: name, first: first, last: last,
            days: Set(days).count, total: group.map(\.amount).reduce(0, +), note: note
        )
    }
    .sorted {
        if $0.first != $1.first { return $0.first < $1.first }
        return $0.name < $1.name
    }
}

func yearReview(
    year: Int,
    finds: [Find],
    checks: [Checked]
) -> YearReview {
    let yearFinds = finds.filter { yearOf($0.day) == year }
    let yearChecks = checks.filter { yearOf($0.day) == year }
    let previous = finds.filter { yearOf($0.day) == year - 1 }
    let findDays = Set(yearFinds.map(\.day))
    let found = Set(yearFinds.map(\.speciesId))

    let months = Dictionary(grouping: yearFinds) {
        Calendar.current.component(.month, from: $0.day)
    }
    .map { MonthLog(month: $0.key, names: Set($0.value.map(\.speciesName)).sorted()) }
    .sorted { $0.month < $1.month }

    return YearReview(
        daysOut: findDays.union(yearChecks.map(\.day)).count,
        findDays: findDays.count,
        spotCount: Set(yearFinds.map(\.spotId)).union(yearChecks.map(\.spotId)).count,
        species: speciesYears(yearFinds, previous: previous, year: year),
        months: months,
        missed: speciesYears(
            previous.filter { !found.contains($0.speciesId) },
            previous: [],
            year: year - 1
        )
    )
}
