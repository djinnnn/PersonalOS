import SwiftUI
import EventKit
import UserNotifications
import PersonalCore

struct ExternalEvent: Identifiable {
    let id: String; let title: String; let start: Date; let end: Date; let allDay: Bool
}
@MainActor final class AppleBridge: ObservableObject {
    private let store = EKEventStore()
    @Published var events: [ExternalEvent] = []
    @Published var message = "尚未读取苹果日历"
    @Published var calendars: [EKCalendar] = []
    @Published var reminderLists: [EKCalendar] = []
    func loadEvents(from: Date, to: Date) async {
        do {
            guard try await store.requestFullAccessToEvents() else { message = "日历访问未授权"; return }
            calendars = store.calendars(for:.event).filter(\.allowsContentModifications)
            events = store.events(matching:store.predicateForEvents(withStart:from,end:to,calendars:nil)).filter { !($0.notes ?? "").contains("[PersonalOS:") }.map { ExternalEvent(id: $0.eventIdentifier ?? UUID().uuidString, title:$0.title ?? "日程",start:$0.startDate,end:$0.endDate,allDay:$0.isAllDay) }
            message = "已读取 \(events.count) 条外部日程"
        } catch { message = error.localizedDescription }
    }
    func loadLists() async {
        do { guard try await store.requestFullAccessToReminders() else { message = "提醒事项未授权"; return }; reminderLists = store.calendars(for:.reminder).filter(\.allowsContentModifications); message = "已读取提醒事项清单" }
        catch { message = error.localizedDescription }
    }
    // Explicit publish only. Match the stable marker, never title alone; bounded scan.
    func publish(_ record: Record, calendarID: String) async {
        do {
            guard try await store.requestFullAccessToEvents(), let start = record.start, let end = record.end, end > start, let calendar = store.calendar(withIdentifier:calendarID), calendar.allowsContentModifications else { message = "需授权并选择可写日历和有效时间段"; return }
            let marker = CoreLogic.marker(record.id)
            let from = Calendar.current.date(byAdding:.year,value:-2,to:start) ?? start
            let to = Calendar.current.date(byAdding:.year,value:2,to:start) ?? end
            let matches = store.events(matching:store.predicateForEvents(withStart:from,end:to,calendars:nil)).filter { ($0.notes ?? "").contains(marker) }
            guard matches.count <= 1 else { message = "发现重复日程，停止写入，请在苹果日历核对"; return }
            let event = matches.first ?? EKEvent(eventStore:store)
            event.calendar = calendar; event.title = record.text; event.startDate = start; event.endDate = end
            event.notes = [marker,record.detail,record.notionURL].filter{ !$0.isEmpty }.joined(separator:"\n")
            try store.save(event,span:.thisEvent,commit:true); message = "已写入：\(calendar.title) · \(record.text)"
        } catch { message = "日历写入失败：\(error.localizedDescription)" }
    }
    private func allReminders() async -> [EKReminder]? {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching:store.predicateForReminders(in:nil)) { continuation.resume(returning:$0) }
        }
    }
    func publishReminder(_ record: Record, listID: String) async {
        do {
            guard try await store.requestFullAccessToReminders(), let list = store.calendar(withIdentifier:listID), list.allowsContentModifications else { message = "需授权并选择提醒事项清单"; return }
            guard let reminders = await allReminders() else { message = "提醒事项查询失败，停止写入"; return }
            let marker = CoreLogic.marker(record.id)
            let found = reminders.filter { ($0.notes ?? "").contains(marker) }
            guard found.count <= 1 else { message = "发现重复提醒事项，停止写入"; return }
            let r = found.first ?? EKReminder(eventStore:store)
            r.calendar = list; r.title = record.text; r.notes = [marker,record.detail,record.notionURL].filter{ !$0.isEmpty }.joined(separator:"\n")
            r.dueDateComponents = record.due.map { Calendar.current.dateComponents([.year,.month,.day,.hour,.minute],from:$0) }
            r.isCompleted = record.status == "已完成"
            try store.save(r,commit:true); message = "已写入提醒事项：\(record.text)"
        } catch { message = "提醒事项写入失败：\(error.localizedDescription)" }
    }
    func pullCompletion(_ records: [Record]) async {
        do {
            guard try await store.requestFullAccessToReminders(), let all = await allReminders() else { message = "无法读取提醒事项"; return }
            var n = 0
            for task in records where task.type == .task {
                let matching = all.filter { ($0.notes ?? "").contains(CoreLogic.marker(task.id)) }
                if matching.count == 1, let r = matching.first, r.isCompleted != (task.status == "已完成") {
                    task.status = r.isCompleted ? "已完成" : "待安排"
                    // Preserve the source date, including unknown, rather than
                    // treating the import time as the task's completion time.
                    task.completedAt = r.isCompleted ? r.completionDate : nil
                    task.touch(); n += 1
                }
            }
            message = "已读取 \(n) 项任务完成状态"
        } catch { message = error.localizedDescription }
    }
}
@MainActor enum Alerts {
    static func configureReviews() async -> String {
        let center = UNUserNotificationCenter.current()
        do {
            guard try await center.requestAuthorization(options:[.alert,.sound,.badge]) else { return "通知权限未授权" }
            for (id,title,body,components) in [("daily","每日复盘","记录实际成果、计划偏差与明天重点",DateComponents(hour:22,minute:30)),("weekly","每周复盘","检查长期目标、时间投入和下周重点",DateComponents(hour:20,minute:0,weekday:1))] {
                let content = UNMutableNotificationContent(); content.title = title; content.body = body; content.sound = .default
                try await center.add(UNNotificationRequest(identifier:id,content:content,trigger:UNCalendarNotificationTrigger(dateMatching:components,repeats:true)))
            }
            return "本设备已安排每日 22:30、周日 20:00 复盘提醒"
        } catch { return error.localizedDescription }
    }
}
