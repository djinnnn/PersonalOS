import SwiftUI
import SwiftData
import UserNotifications
import PersonalCore
#if os(macOS)
import AppKit
#else
import UIKit
#endif

func copyText(_ text: String) {
    #if os(macOS)
    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text,forType:.string)
    #else
    UIPasteboard.general.string = text
    #endif
}
@MainActor struct Dashboard: View {
    @Environment(\.modelContext) private var db
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort:\Record.created, order:.reverse) private var records: [Record]
    @Query(sort:\Category.name) private var categories: [Category]
    @StateObject private var apple = AppleBridge()
    @StateObject private var timerNotifications = TimerNotifications()
    @Binding var pinned: Bool
    @State private var input = ""
    @State private var message = ""
    @State private var day = Date()
    @State private var days = 1
    @State private var mode = "对比"
    @State private var colorMode = "分类"
    @State private var addKind: Kind?
    @State private var edit: Record?
    @State private var draftPlan: Record?
    @State private var showCategories = false
    @State private var showHistory = false
    @State private var showSettings = false
    @State private var showReview = false
    @State private var classifyItem: Record?
    @State private var categoryFilter: UUID?
    @State private var calendarID = ""
    @State private var listID = ""
    @State private var pendingPublish: Record?
    @State private var confirmPull = false
    @FocusState private var inboxFocus: Bool
    private var live: [Record] { records.filter{ !$0.archived } }
    private var goals: [Record] { live.filter{ $0.type == .goal && $0.status != "已完成" } }
    private var projects: [Record] { live.filter{ $0.type == .project } }
    private var tasks: [Record] { live.filter{ $0.type == .task } }
    private var active: [Record] { live.filter(SessionClock.isRunning) }
    private var timers: [Record] { live.filter { SessionClock.isRunning($0) || SessionClock.isPaused($0) } }
    private var today: Date { Calendar.current.startOfDay(for:.now) }
    private func persist() { do { try db.save() } catch { message = "保存失败：\(error.localizedDescription)" } }
    private func saveInbox() {
        guard !input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }
        do {
            _ = try OriginalCapture.save(input, categories: categories, in: db)
            input = ""
            message = "原文已保存（本地关键词分类，未调用 AI）"
        } catch {
            message = "保存失败，输入已保留，请重试：\(error.localizedDescription)"
        }
    }
    private func perform(_ operation: () throws -> Void) {
        do {
            try operation()
            message=""
            timerNotifications.reconcile(records:try db.fetch(FetchDescriptor<Record>()))
        } catch { message="操作未完成：\(error.localizedDescription)" }
    }
    private func begin(_ task: Record) {
        perform {
            if let paused=timers.first(where: { SessionClock.isPaused($0) && $0.taskID == task.id }) {
                _ = try LocalTimer.resume(paused,in:db)
            } else { _ = try LocalTimer.begin(task,in:db) }
        }
    }
    private var plannedTasks: [Record] { tasks.filter { t in t.status != "已完成" && (t.due.map { $0 < Calendar.current.date(byAdding:.day,value:7,to:today)! } ?? false) } }
    private var dueToday: [Record] { tasks.filter { t in t.due.map{ Calendar.current.isDate($0,inSameDayAs:today) || ($0 < today && t.status != "已完成") } ?? false } }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                VStack(alignment:.leading,spacing:2) { Text("Personal OS").font(.title2.bold()); Text(Date.now,format:.dateTime.month().day().weekday(.wide)).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                #if os(macOS)
                Button { pinned.toggle() } label: { Image(systemName:pinned ? "pin.fill" : "pin") }.help("始终置顶")
                #endif
                Button { showSettings.toggle() } label: { Image(systemName:"gearshape") }.accessibilityLabel("设置")
            }.padding(14)
            Divider()
            // The goals are intentionally outside the scrolling content.
            VStack(alignment:.leading,spacing:7) {
                HStack { Label("长期目标",systemImage:"target").font(.headline); Spacer(); addButton(.goal) }
                if goals.isEmpty { Text("添加未来 30–60 天需要完成的目标").font(.caption).foregroundStyle(.secondary) }
                ForEach(goals.prefix(4)) { g in
                    Button { edit = g } label: { HStack(alignment:.top,spacing:8) { Circle().fill(displayColor(g,categories:categories,records:records)).frame(width:8,height:8).padding(.top,5); VStack(alignment:.leading) { Text(g.text).lineLimit(2); if let due = g.due { Text(due,format:.dateTime.month().day()).font(.caption2).foregroundStyle(.secondary) } }; Spacer(); if stagnant(g) { Image(systemName:"clock.badge.exclamationmark").foregroundStyle(.orange).help("近3天无关联记录，不代表没有工作") } } }.buttonStyle(.plain)
                }
                if goals.count > 4 { Button("查看全部 \(goals.count) 个目标") { showHistory = true }.font(.caption) }
            }.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(.thinMaterial)
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    if !timers.isEmpty { timerSection }
                    section("本周重点",kind:.task) { if plannedTasks.isEmpty { muted("尚无本周有截止日期的任务") }; ForEach(plannedTasks.prefix(5)) { taskRow($0) } }
                    section("今日 To-do",kind:.task) { if dueToday.isEmpty { muted("尚无今日任务") }; ForEach(dueToday) { taskRow($0) }; DisclosureGroup("待安排 / 其他任务") { ForEach(tasks.filter{ t in !dueToday.contains(where:{$0.id == t.id}) }) { taskRow($0) } } }
                    timelineSection
                    section("关联项目",kind:.project) { if projects.isEmpty { muted("添加项目和对应 Notion 页面链接") }; ForEach(projects) { p in HStack { Button { edit = p } label: { Text(p.text).lineLimit(2) }.buttonStyle(.plain); Spacer(); if let url = URL(string:p.notionURL), url.scheme == "https" { Link(destination:url) { Image(systemName:"link") }.help("打开项目资料") } } } }
                    DisclosureGroup("原始记录 · \(live.filter{$0.type == .inbox}.count)") { ForEach(live.filter{$0.type == .inbox}.prefix(30)) { item in VStack(alignment:.leading,spacing:5) { Text(item.text).textSelection(.enabled); HStack { Text(categories.first(where:{$0.id == item.categoryID})?.name ?? "未分类").font(.caption).foregroundStyle(.secondary); Spacer(); Button("分类 / 关联") { edit = item }.font(.caption); Button("ChatGPT") { classifyItem = item }.font(.caption); Button("提取任务") { perform { edit = try LocalRecords.extractTask(from:item,in:db) } }.font(.caption) }; Divider() } } }
                    Button { showReview = true } label: { Label("每日 / 每周复盘",systemImage:"chart.bar.xaxis") }
                    Button { showHistory = true } label: { Label("全部记录与历史",systemImage:"clock.arrow.circlepath") }.accessibilityIdentifier("history.open")
                }.padding(12)
            }.accessibilityIdentifier("dashboard.scroll")
            Divider()
            VStack(alignment:.leading,spacing:6) {
                Label("AI Inbox · 原文保留",systemImage:"tray").font(.caption.bold())
                TextEditor(text:$input).font(.body).frame(height:70).scrollContentBackground(.hidden).padding(5).background(Color.secondary.opacity(0.10),in:RoundedRectangle(cornerRadius:8)).focused($inboxFocus).accessibilityLabel("原文输入").accessibilityIdentifier("inbox.input")
                HStack { Button("复制给 ChatGPT") { copyText(classificationPrompt(input)); message = "已复制分类请求，原文不改写" }.disabled(input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty); Spacer(); Button("保存原文") { saveInbox() }.buttonStyle(.borderedProminent).disabled(input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }
                if !message.isEmpty { Text(message).font(.caption2).foregroundStyle(.secondary).textSelection(.enabled) }
            }.padding(12).background(.regularMaterial)
        }
        .buttonStyle(.borderless)
        .onAppear { timerNotifications.reconcile(records:records) }
        .onChange(of:scenePhase) { _, phase in if phase == .active { timerNotifications.reconcile(records:records) } }
        .onReceive(NotificationCenter.default.publisher(for:ModelContext.didSave)) { _ in
            do { timerNotifications.reconcile(records:try db.fetch(FetchDescriptor<Record>())) }
            catch { message="读取计时状态失败：\(error.localizedDescription)" }
        }
        .sheet(item:$addKind) { kind in RecordEditor(kind:kind,item:nil,categories:categories,records:records) }
        .sheet(item:$edit) { item in RecordEditor(kind:item.type,item:item,categories:categories,records:records) }
        .sheet(item:$draftPlan) { item in RecordEditor(kind:.plan,item:item,categories:categories,records:records,isDraft:true) }
        .sheet(isPresented:$showCategories) { CategoryEditor(categories:categories) }
        .sheet(isPresented:$showHistory) { NavigationStack { List(records) { item in Button { showHistory = false; DispatchQueue.main.asyncAfter(deadline:.now()+0.3) { edit = item } } label: { VStack(alignment:.leading) { Text(item.text).lineLimit(2); Text(item.type.title + (item.archived ? "（已归档）" : "") + " · " + item.created.formatted()).font(.caption).foregroundStyle(.secondary) } }.accessibilityIdentifier("history.row.\(item.kind).\(item.id)") }.navigationTitle("全部记录").toolbar{Button("关闭"){showHistory=false}} }.frame(minWidth:340,minHeight:400) }
        .sheet(isPresented:$showSettings) { settings }
        .sheet(item:$classifyItem) { item in ClassificationBridge(item:item,categories:categories,records:records) }
        .sheet(isPresented:$showReview) { ReviewView(records:live,categories:categories,onSave:{db.insert($0);persist()}) }
        .confirmationDialog("确认写入苹果系统？",isPresented:Binding(get:{pendingPublish != nil},set:{if !$0 {pendingPublish=nil}}),titleVisibility:.visible,presenting:pendingPublish) { item in Button(item.type == .task ? "写入提醒事项" : "写入日历") { Task { if item.type == .task { await apple.publishReminder(item,listID:listID) } else { await apple.publish(item,calendarID:calendarID) }; message = apple.message }; pendingPublish = nil }; Button("取消",role:.cancel){pendingPublish=nil} } message:{item in Text(item.text + "\n已选择的日历或清单将收到该记录。")}
    }
    private func stagnant(_ g: Record) -> Bool { let latest = live.filter { $0.goalID == g.id && $0.type == .actual }.compactMap(\.end).max() ?? g.created; return Date.now.timeIntervalSince(latest)>3*86400 }
    private func muted(_ text:String)->some View { Text(text).font(.caption).foregroundStyle(.secondary) }
    private func addButton(_ kind:Kind)->some View { Button { addKind=kind } label:{Image(systemName:"plus.circle")}.accessibilityLabel("添加\(kind.title)") }
    private func section<C:View>(_ title:String,kind:Kind,@ViewBuilder content:()->C)->some View { VStack(alignment:.leading,spacing:9){ HStack{Text(title).font(.headline);Spacer();addButton(kind)};content() }.padding(10).background(Color.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:10)) }
    private func taskRow(_ t:Record)->some View {
        HStack(alignment:.center,spacing:8) {
            Button { perform { try LocalRecords.setTaskStatus(t,status:t.status == "已完成" ? "待安排" : "已完成",in:db) } } label: { Image(systemName:t.status == "已完成" ? "checkmark.circle.fill" : "circle").foregroundStyle(displayColor(t,categories:categories,records:records)) }.accessibilityLabel("切换完成状态").accessibilityIdentifier("task.complete.\(t.id)").accessibilityValue(t.status == "已完成" ? "已完成" : "未完成")
            Button { edit=t } label:{Text(t.text).strikethrough(t.status == "已完成").lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(.plain)
            if t.status != "已完成" { Button { let plan=Record(.plan,text:t.text);plan.taskID=t.id;plan.categoryID=t.categoryID;plan.projectID=t.projectID;plan.goalID=t.goalID;plan.start=Date();plan.end=Date().addingTimeInterval(Double(t.estimate)*60);plan.estimate=t.estimate;plan.status="已计划";draftPlan=plan } label:{Image(systemName:"calendar.badge.plus")}.accessibilityLabel("创建计划时间块").accessibilityIdentifier("task.plan.\(t.id)"); Button { begin(t) } label:{Image(systemName:"play.circle")}.accessibilityLabel("开始或继续计时").accessibilityIdentifier("task.start.\(t.id)") }
            if !listID.isEmpty { Button { pendingPublish=t } label:{Image(systemName:"bell")}.accessibilityLabel("同步提醒事项") }
        }.font(.subheadline)
    }
    private var timerSection: some View {
        VStack(alignment:.leading,spacing:8) {
            Text(active.count > 1 ? "计时冲突：请暂停或结束重复记录" : "当前任务").font(.headline)
            ForEach(timers) { item in
                TimelineView(.periodic(from:.now,by:1)) { tick in
                    let elapsed=SessionClock.elapsed(item,records:records,now:tick.date)
                    let remaining=SessionClock.remaining(item,records:records,now:tick.date)
                    VStack(alignment:.leading,spacing:6) {
                        Text(item.text).font(.headline)
                        Text(Duration.seconds(elapsed).formatted(.time(pattern:.hourMinuteSecond)))
                            .font(.title.monospacedDigit()).accessibilityIdentifier("timer.elapsed.\(item.id)")
                        Text(SessionClock.isPaused(item) ? "已暂停（暂停时间不计入实际）" : "计时中")
                            .font(.caption).accessibilityIdentifier("timer.state.\(item.id)")
                        Text("预算 \(item.estimate) 分钟 · " + (remaining >= 0 ? "剩余 \(Int(ceil(remaining/60))) 分钟" : "超时 \(Int(ceil(-remaining/60))) 分钟"))
                            .font(.caption).foregroundStyle(remaining < 0 ? Color.orange : .secondary)
                            .accessibilityIdentifier("timer.budget.\(item.id)")
                        HStack {
                            if SessionClock.isPaused(item) {
                                Button("继续") { perform { _ = try LocalTimer.resume(item,in:db) } }.accessibilityIdentifier("timer.resume.\(item.id)")
                            } else {
                                Button("暂停") { perform { try LocalTimer.pause(item,in:db) } }.accessibilityIdentifier("timer.pause.\(item.id)")
                            }
                            Button("延长15分钟") { perform { try LocalTimer.extend(item,in:db) } }.accessibilityIdentifier("timer.extend.\(item.id)")
                        }
                        HStack {
                            Button("结束记录") { perform { try LocalTimer.finish(item,in:db) } }.accessibilityIdentifier("timer.finish.\(item.id)")
                            Button("结束并完成任务") { perform { try LocalTimer.finish(item,completeTask:true,in:db) } }.accessibilityIdentifier("timer.complete.\(item.id)")
                        }
                    }
                }
            }
            if !timerNotifications.message.isEmpty { Text(timerNotifications.message).font(.caption).foregroundStyle(.secondary) }
        }.padding(10).background(Color.secondary.opacity(0.12),in:RoundedRectangle(cornerRadius:10))
    }
    private var timelineSection: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack{Text("时间轴").font(.headline);Spacer();addButton(.plan);addButton(.actual)}
            HStack{Button{day=Calendar.current.date(byAdding:.day,value:-days,to:day) ?? day}label:{Image(systemName:"chevron.left")};Spacer();Text(day,format:.dateTime.month().day()).font(.subheadline);Button("今天"){day=Date()};Spacer();Button{day=Calendar.current.date(byAdding:.day,value:days,to:day) ?? day}label:{Image(systemName:"chevron.right")}}
            Picker("日期范围",selection:$days){Text("日").tag(1);Text("3日").tag(3);Text("周").tag(7)}.pickerStyle(.segmented)
            Picker("模式",selection:$mode){ForEach(["计划","实际","对比"],id:\.self){Text($0)}}.pickerStyle(.segmented)
            HStack { Picker("着色",selection:$colorMode){ForEach(["分类","项目","状态"],id:\.self){Text($0)}}; Picker("筛选",selection:$categoryFilter){Text("全部").tag(UUID?.none); ForEach(categories.filter{ !$0.archived }){Text($0.name).tag(Optional($0.id))}} }.font(.caption)
            ScheduleTimeline(date:day,days:days,mode:mode,colorMode:colorMode,records:live.filter{categoryFilter==nil || CategoryRules.categoryID(for:$0,records:records)==categoryFilter},categories:categories,external:categoryFilter==nil ? apple.events : [],onEdit:{edit=$0})
            Text("计划与实际记录独立；空白表示没有记录。点选色块编辑。").font(.caption2).foregroundStyle(.secondary)
            if !calendarID.isEmpty { DisclosureGroup("同步已选时间块到苹果日历") { ForEach(live.filter{ $0.type == .plan || ($0.type == .actual && $0.end != nil) }.prefix(25)) { item in Button{pendingPublish=item}label:{HStack{Text(item.text).lineLimit(1);Spacer();Image(systemName:"calendar.badge.plus")}} } } }
            Button("读取苹果日历") { Task { let start=Calendar.current.startOfDay(for:day); await apple.loadEvents(from:start,to:Calendar.current.date(byAdding:.day,value:days,to:start) ?? start); message=apple.message } }.font(.caption)
        }
    }
    private var settings:some View { NavigationStack { Form {
        Section("分类及显示") { Button("自定义分类与 HEX 颜色") { showSettings=false; DispatchQueue.main.asyncAfter(deadline:.now()+0.3){showCategories=true} }; Text("云端配置：\((Bundle.main.object(forInfoDictionaryKey:"PersonalOSCloudEnabled") as? String == "YES") ? "CloudKit 构建" : "本地构建")").font(.caption) }
        Section("Apple 日历 / 提醒事项") { Button("授权并读取日历与提醒事项") { Task { let start=Calendar.current.startOfDay(for:day);await apple.loadEvents(from:start,to:Calendar.current.date(byAdding:.day,value:days,to:start) ?? start);await apple.loadLists();message=apple.message } }; Picker("写入日历",selection:$calendarID){Text("未选择").tag("");ForEach(apple.calendars,id:\.calendarIdentifier){Text($0.title).tag($0.calendarIdentifier)}}; Picker("写入清单",selection:$listID){Text("未选择").tag("");ForEach(apple.reminderLists,id:\.calendarIdentifier){Text($0.title).tag($0.calendarIdentifier)}}; Button("从提醒事项读取完成状态") { confirmPull=true }.confirmationDialog("将已关联提醒事项的完成状态读入工作台？",isPresented:$confirmPull){Button("确认读取"){Task{await apple.pullCompletion(tasks);persist();message=apple.message}}}; Text(apple.message).font(.caption); Text("同步需手动确认；建议只用一台设备发布，避免同时写入。") .font(.caption) }
        Section("计时提醒") { Button("授权本设备计时提醒") { Task { await timerNotifications.requestPermission(records:records) } }; Text(timerNotifications.message).font(.caption); Text("未授权也可计时；暂停、继续、延长和结束后会更新本设备提醒。已超时的记录不重复安排提醒。").font(.caption) }
        Section("复盘通知"){Button("设置本设备每日 22:30、周日 20:00 提醒"){Task{message=await Alerts.configureReviews()}};Button("关闭复盘通知"){UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:["daily","weekly"]);message="已关闭本设备复盘提醒"}}
        Section("初始设置") { Button("添加示例分类（仅分类，不添加虚假任务）") { for (n,c) in [("科研","#779AC8"),("职业发展","#AA92C4"),("学习成长","#7BAF98"),("行政事务","#D6AF76"),("社交娱乐","#D88D98"),("日常生活","#A4ADB9")] where !categories.contains(where:{$0.name==n}) { db.insert(Category(name:n,hex:c)) };persist() }; Button("复制 AI 分类上下文") { copyText(classificationPrompt("[在此输入原文]"));message="已复制" }; if !message.isEmpty{Text(message).font(.caption)} }
    }.navigationTitle("设置").toolbar{Button("关闭"){showSettings=false}} }.frame(minWidth:340,minHeight:400) }
    private func classificationPrompt(_ raw:String)->String { "作为我的 Personal OS 助手，仅为原文添加分类、标签、项目/目标关联和候选任务；不改写、不擅自安排或同步。\n分类：\(categories.filter{ !$0.archived }.map(\.name).joined(separator:"、"))\n目标：\(goals.map(\.text).joined(separator:"、"))\n项目：\(projects.map(\.text).joined(separator:"、"))\n原文：\n\(raw)" }
}
