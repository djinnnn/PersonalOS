import SwiftUI
import UserNotifications

// All writes are serialized: a late permission/query callback cannot leave an
// older notification queued after the newest pause/end/resume reconciliation.
@MainActor final class TimerNotifications: ObservableObject {
    @Published private(set) var message=""
    private var pending: Task<Void,Never>?
    private var generation=0

    func reconcile(records: [Record]) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ui-test-store") { return }
        #endif
        generation += 1
        let version=generation
        let plans=SessionClock.notifications(records:records,now:.now)
        let legacyIDs=records.filter{$0.type == .actual}.map{$0.id.uuidString}
        let previous=pending
        pending=Task { [weak self] in
            await previous?.value
            guard let self, self.generation == version else { return }
            let center=UNUserNotificationCenter.current()
            let settings=await center.notificationSettings()
            guard self.generation == version else { return }
            let old=await center.pendingNotificationRequests()
            guard self.generation == version else { return }
            center.removePendingNotificationRequests(withIdentifiers:old.map(\.identifier).filter{$0.hasPrefix("PersonalOS.timer.") || legacyIDs.contains($0)})
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                self.message=plans.isEmpty ? "" : "计时已保存；系统提醒尚未开启，可在设置中授权。"
                return
            }
            do {
                for plan in plans {
                    guard self.generation == version else { return }
                    let remaining=plan.deadline.timeIntervalSinceNow
                    guard remaining > 0 else { continue }
                    let content=UNMutableNotificationContent()
                    content.title="任务时间检查"; content.body="\(plan.title)：继续、暂停或结束？"; content.sound = .default
                    try await center.add(UNNotificationRequest(identifier:plan.id,content:content,trigger:UNTimeIntervalNotificationTrigger(timeInterval:max(1,remaining),repeats:false)))
                }
                if self.generation == version { self.message="" }
            } catch { if self.generation == version { self.message="计时已保存，系统提醒失败：\(error.localizedDescription)" } }
        }
    }
    func requestPermission(records: [Record]) async {
        do {
            let allowed=try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])
            message=allowed ? "计时提醒已授权" : "通知权限未授权；计时和实际记录仍可使用。"
            reconcile(records:records)
        } catch { message="通知授权失败：\(error.localizedDescription)" }
    }
}
