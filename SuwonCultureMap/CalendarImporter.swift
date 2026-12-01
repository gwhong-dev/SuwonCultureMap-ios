//
//  CalendarImporter.swift
//  SuwonCultureMap
//
//  웹의 "캘린더에 저장" (.ics) 을 iOS 기본 "일정 추가" 화면으로 띄운다.
//  웹뷰는 사파리와 달리 .ics 를 열어 주지 않아서 앱이 직접 읽는다.
//  EKEventEditViewController 는 iOS 17+ 에서 캘린더 권한 없이 쓸 수 있다 (사용자가 직접 저장을 누름).
//

import EventKit
import EventKitUI
import UIKit

/// .ics 안의 일정 하나 (필요한 값만)
struct ICSEvent: Equatable {
    var title: String
    var start: Date
    var end: Date?
    var isAllDay: Bool
    var location: String?
    var notes: String?
    var url: URL?
}

enum ICSParser {
    static func parseFirstEvent(_ text: String) -> ICSEvent? {
        // 접힌 줄(다음 줄이 공백 · 탭으로 시작) 펴기
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var lines: [String] = []
        for raw in normalized.components(separatedBy: "\n") {
            if let first = raw.first, first == " " || first == "\t", !lines.isEmpty {
                lines[lines.count - 1] += raw.dropFirst()
            } else {
                lines.append(raw)
            }
        }

        var inEvent = false
        var props: [String: (params: [String: String], value: String)] = [:]
        for line in lines {
            if line == "BEGIN:VEVENT" { inEvent = true; continue }
            if line == "END:VEVENT" { break }
            guard inEvent, let colon = line.firstIndex(of: ":") else { continue }
            let head = line[..<colon]
            let value = String(line[line.index(after: colon)...])
            let parts = head.split(separator: ";").map(String.init)
            guard let name = parts.first?.uppercased() else { continue }
            var params: [String: String] = [:]
            for p in parts.dropFirst() {
                let kv = p.split(separator: "=", maxSplits: 1).map(String.init)
                if kv.count == 2 { params[kv[0].uppercased()] = kv[1] }
            }
            if props[name] == nil { props[name] = (params, value) }
        }

        guard let dtStart = props["DTSTART"],
              let start = parseDate(dtStart.value, params: dtStart.params) else { return nil }
        let isAllDay = dtStart.params["VALUE"] == "DATE" || dtStart.value.count == 8
        var end = props["DTEND"].flatMap { parseDate($0.value, params: $0.params) }
        // 종일 일정의 DTEND 는 "다음 날" (끝 날짜 미포함) → iOS 에는 마지막 날로 넣는다
        if isAllDay, let e = end {
            end = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: e)
        }

        return ICSEvent(
            title: unescape(props["SUMMARY"]?.value ?? ""),
            start: start,
            end: end,
            isAllDay: isAllDay,
            location: props["LOCATION"].map { unescape($0.value) },
            notes: props["DESCRIPTION"].map { unescape($0.value) },
            url: props["URL"].flatMap { URL(string: $0.value) }
        )
    }

    static func parseDate(_ value: String, params: [String: String]) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        if value.count == 8 {
            f.dateFormat = "yyyyMMdd"
            f.timeZone = .current
        } else if value.hasSuffix("Z") {
            f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
            f.timeZone = TimeZone(identifier: "UTC")
        } else {
            f.dateFormat = "yyyyMMdd'T'HHmmss"
            f.timeZone = params["TZID"].flatMap(TimeZone.init(identifier:)) ?? TimeZone(identifier: "Asia/Seoul")
        }
        return f.date(from: value)
    }

    static func unescape(_ s: String) -> String {
        var out = ""
        var it = s.makeIterator()
        while let c = it.next() {
            guard c == "\\", let n = it.next() else { out.append(c); continue }
            switch n {
            case "n", "N": out.append("\n")
            default: out.append(n) // \, \; \\
            }
        }
        return out
    }
}

@MainActor
final class CalendarImporter: NSObject, EKEventEditViewDelegate {
    static let shared = CalendarImporter()
    private let store = EKEventStore()
    private var isWarm = false

    /// 앱이 뜬 뒤 한 번: 일정 편집 화면을 미리 만들어 둔다 (처음 띄울 때 원격 화면을 붙이느라 1~2초 빈 화면이 생김)
    func warmUp() {
        guard !isWarm else { return }
        isWarm = true
        let editor = EKEventEditViewController()
        editor.eventStore = store
        editor.loadViewIfNeeded()
    }

    func present(_ ics: ICSEvent, from presenter: UIViewController) {
        let event = EKEvent(eventStore: store)
        event.title = ics.title
        event.startDate = ics.start
        event.endDate = ics.end ?? ics.start.addingTimeInterval(ics.isAllDay ? 0 : 3600)
        event.isAllDay = ics.isAllDay
        event.location = ics.location
        event.notes = ics.notes
        event.url = ics.url

        let editor = EKEventEditViewController()
        editor.eventStore = store
        editor.event = event
        editor.editViewDelegate = self
        presenter.present(editor, animated: true)
    }

    func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
        controller.dismiss(animated: true)
    }
}
