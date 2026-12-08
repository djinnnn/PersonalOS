import Foundation
import SwiftData
import PersonalCore

enum WorkflowError: LocalizedError {
    case invalid(String)
    var errorDescription: String? { if case .invalid(let message) = self { return message }; return nil }
}

// Value snapshots make an edit atomic without rolling back unrelated pending edits.
struct RecordState: Equatable {
    var kind: String
    var text: String
    var detail: String
    var created: Date
    var modified: Date
    var start: Date?
    var end: Date?
    var due: Date?
    var categoryID: UUID?
    var projectID: UUID?
    var goalID: UUID?
    var sourceID: UUID?
    var taskID: UUID?
    var status: String
    var notionURL: String
    var tags: String
    var estimate: Int
    var archived: Bool
    var completedAt: Date?
    var sessionID: UUID?
    var colorHex: String

    init(_ r: Record) {
        kind=r.kind; text=r.text; detail=r.detail; created=r.created; modified=r.modified
        start=r.start; end=r.end; due=r.due; categoryID=r.categoryID; projectID=r.projectID
        goalID=r.goalID; sourceID=r.sourceID; taskID=r.taskID; status=r.status
        notionURL=r.notionURL; tags=r.tags; estimate=r.estimate; archived=r.archived
        completedAt=r.completedAt; sessionID=r.sessionID; colorHex=r.colorHex
    }
    func restore(_ r: Record) {
        r.kind=kind; r.text=text; r.detail=detail; r.created=created; r.modified=modified
        r.start=start; r.end=end; r.due=due; r.categoryID=categoryID; r.projectID=projectID
        r.goalID=goalID; r.sourceID=sourceID; r.taskID=taskID; r.status=status
        r.notionURL=notionURL; r.tags=tags; r.estimate=estimate; r.archived=archived
        r.completedAt=completedAt; r.sessionID=sessionID; r.colorHex=colorHex
    }
}

@MainActor enum LocalMutation {
    static func save(in context: ModelContext, originals: [(Record, RecordState)] = [],
                     inserted: [Record] = [], commit: (() throws -> Void)? = nil) throws {
        do { if let commit { try commit() } else { try context.save() } }
        catch {
            for (record, state) in originals { state.restore(record) }
            for record in inserted { context.delete(record) }
            throw error
        }
    }
}

enum CategoryRules {
    static func hex(_ id: UUID?, in categories: [Category]) -> String {
        var cursor = id
        var seen = Set<UUID>()
        while let current = cursor, seen.insert(current).inserted,
              let category = categories.first(where: { $0.id == current }) {
            if !category.inheritsParentColor || category.parentID == nil { return category.hex }
            cursor = category.parentID
        }
        return "#A4ADB9"
    }
    static func categoryID(for record: Record, records: [Record]) -> UUID? {
        record.categoryID ?? records.first(where: { $0.id == record.projectID })?.categoryID
    }
    static func color(for record: Record, categories: [Category], records: [Record], byProject: Bool = false) -> String {
        let project = record.type == .project ? record : records.first { $0.id == record.projectID }
        if let project, byProject || record.type == .project || record.categoryID == nil {
            if let override = CoreLogic.normalizedHex(project.colorHex) { return override }
            if let id = project.categoryID { return hex(id, in: categories) }
        }
        return hex(record.categoryID, in: categories)
    }
    static func makesCycle(parent: UUID?, itemID: UUID?, categories: [Category]) -> Bool {
        var cursor = parent
        var seen = Set<UUID>()
        while let id = cursor {
            if id == itemID || !seen.insert(id).inserted { return true }
            cursor = categories.first { $0.id == id }?.parentID
        }
        return false
    }
}

@MainActor enum LocalCategories {
    @discardableResult static func save(item: Category?, name: String, hex: String, parent: UUID?,
                                      inherits: Bool, archived: Bool, in context: ModelContext,
                                      commit: (() throws -> Void)? = nil) throws -> Category {
        let all = try context.fetch(FetchDescriptor<Category>())
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let normalized = CoreLogic.normalizedHex(hex) else {
            throw WorkflowError.invalid("请输入名称和有效的六位 HEX 颜色")
        }
        guard !all.contains(where: { $0.id != item?.id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else {
            throw WorkflowError.invalid("分类名称已存在")
        }
        if let parent {
            guard all.contains(where: { $0.id == parent && (!$0.archived || parent == item?.parentID) }) else {
                throw WorkflowError.invalid("父分类不存在或已归档")
            }
        }
        guard !CategoryRules.makesCycle(parent: parent, itemID: item?.id, categories: all) else {
            throw WorkflowError.invalid("父分类不能形成循环")
        }
        let category = item ?? Category(name: name, hex: normalized)
        let previous = (category.name, category.hex, category.parentID, category.inheritsParentColor, category.archived)
        category.name=name; category.hex=normalized; category.parentID=parent
        category.inheritsParentColor=parent != nil && inherits; category.archived=archived
        if item == nil { context.insert(category) }
        do { if let commit { try commit() } else { try context.save() } }
        catch {
            (category.name, category.hex, category.parentID, category.inheritsParentColor, category.archived) = previous
            if item == nil { context.delete(category) }
            throw error
        }
        return category
    }
}

struct ClassificationMetadata: Equatable {
    let categoryID: UUID?
    let projectID: UUID?
    let goalID: UUID?
    let tags: String
    init(_ r: Record) { categoryID=r.categoryID; projectID=r.projectID; goalID=r.goalID; tags=r.tags }
    init(categoryID: UUID?, projectID: UUID?, goalID: UUID?, tags: String) {
        self.categoryID=categoryID; self.projectID=projectID; self.goalID=goalID; self.tags=tags
    }
}

@MainActor enum LocalClassification {
    private struct Payload: Decodable { let category_id: UUID?; let project_id: UUID?; let goal_id: UUID?; let tags: [String] }
    static func decode(_ json: String, categories: [Category], records: [Record]) throws -> ClassificationMetadata {
        let data = Data(json.utf8)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(object.keys) == Set(["category_id", "project_id", "goal_id", "tags"]) else {
            throw WorkflowError.invalid("JSON 必须且只能包含 category_id、project_id、goal_id、tags；原文未修改")
        }
        let p = try JSONDecoder().decode(Payload.self, from: data)
        guard (p.category_id == nil || categories.contains { $0.id == p.category_id && !$0.archived }),
              (p.project_id == nil || records.contains { $0.id == p.project_id && $0.type == .project && !$0.archived }),
              (p.goal_id == nil || records.contains { $0.id == p.goal_id && $0.type == .goal && !$0.archived }) else {
            throw WorkflowError.invalid("包含未知或已归档的分类、项目、目标 ID；原文未修改")
        }
        return ClassificationMetadata(categoryID: p.category_id, projectID: p.project_id, goalID: p.goal_id, tags: p.tags.joined(separator: ", "))
    }
    @discardableResult static func apply(_ metadata: ClassificationMetadata, to item: Record,
                                       in context: ModelContext, commit: (() throws -> Void)? = nil) throws -> ClassificationMetadata {
        guard item.type == .inbox else { throw WorkflowError.invalid("只能对原始记录应用分类") }
        let categories=try context.fetch(FetchDescriptor<Category>())
        let records=try context.fetch(FetchDescriptor<Record>())
        guard metadata.categoryID == nil || categories.contains(where: { $0.id == metadata.categoryID }),
              metadata.projectID == nil || records.contains(where: { $0.id == metadata.projectID && $0.type == .project }),
              metadata.goalID == nil || records.contains(where: { $0.id == metadata.goalID && $0.type == .goal }) else {
            throw WorkflowError.invalid("分类或关联 ID 不存在，未修改记录")
        }
        let previous = ClassificationMetadata(item)
        let state = RecordState(item)
        item.categoryID=metadata.categoryID; item.projectID=metadata.projectID
        item.goalID=metadata.goalID; item.tags=metadata.tags; item.touch()
        try LocalMutation.save(in: context, originals: [(item,state)], commit: commit)
        return previous
    }
    static func local(_ item: Record, categories: [Category]) -> ClassificationMetadata {
        let available = categories.filter { !$0.archived }
        let name = CoreLogic.candidateCategory(text: item.text, names: available.map(\.name))
        return ClassificationMetadata(categoryID: available.first { $0.name == name }?.id,
                                      projectID: item.projectID, goalID: item.goalID, tags: item.tags)
    }
}

@MainActor enum LocalRecords {
    @discardableResult static func save(_ draft: RecordState, item: Record?, isDraft: Bool = false,
                                      in context: ModelContext, now: Date = .now,
                                      commit: (() throws -> Void)? = nil) throws -> Record {
        guard let kind = Kind(rawValue: draft.kind), kind != .planRevision else {
            throw WorkflowError.invalid("历史计划版本只读")
        }
        guard !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              draft.estimate > 0, draft.notionURL.isEmpty || URL(string: draft.notionURL)?.scheme == "https" else {
            throw WorkflowError.invalid("请核对内容、预计时长和 HTTPS 链接")
        }
        if kind == .plan || kind == .actual {
            guard let start = draft.start, let end = draft.end, end > start else {
                throw WorkflowError.invalid("结束时间必须晚于开始")
            }
        }
        if let item, !isDraft {
            guard item.kind == draft.kind else { throw WorkflowError.invalid("不能修改记录类型") }
            if item.type == .inbox, item.text != draft.text { throw WorkflowError.invalid("不能改写原文") }
            if item.type == .actual && item.end == nil { throw WorkflowError.invalid("请先从计时区暂停或结束，再修正实际时段") }
            if RecordState(item) == draft { return item }
        }
        if !draft.colorHex.isEmpty, CoreLogic.normalizedHex(draft.colorHex) == nil { throw WorkflowError.invalid("项目颜色无效") }
        // A failed insertion is marked deleted by SwiftData. Keep the editor's
        // detached draft reusable and create a fresh persistence object per try.
        let record = isDraft ? Record(kind, text: draft.text) : (item ?? Record(kind, text: draft.text))
        if isDraft, let item { record.id = item.id }
        let before = RecordState(record)
        var inserted: [Record] = []
        if item == nil || isDraft { context.insert(record); inserted.append(record) }
        if kind == .plan, item != nil, !isDraft {
            let prior = Record(.planRevision, text: before.text)
            before.restore(prior)
            prior.kind = Kind.planRevision.rawValue; prior.sourceID = record.id
            prior.created = now
            context.insert(prior); inserted.append(prior)
        }
        draft.restore(record)
        if kind == .task {
            record.completedAt = draft.status == "已完成" ? (before.status == "已完成" ? before.completedAt : now) : nil
        }
        record.colorHex = CoreLogic.normalizedHex(record.colorHex) ?? ""
        record.modified = now
        try LocalMutation.save(in: context, originals: [(record,before)], inserted: inserted, commit: commit)
        return record
    }
    static func extractTask(from source: Record, in context: ModelContext) throws -> Record {
        guard source.type == .inbox else { throw WorkflowError.invalid("请选择原始记录") }
        if let existing = try context.fetch(FetchDescriptor<Record>()).first(where: { $0.type == .task && $0.sourceID == source.id }) { return existing }
        let task = Record(.task, text: source.text)
        task.sourceID=source.id; task.categoryID=source.categoryID; task.projectID=source.projectID; task.goalID=source.goalID
        context.insert(task)
        try LocalMutation.save(in: context, inserted: [task])
        return task
    }
    static func setTaskStatus(_ task: Record, status: String, in context: ModelContext,
                              now: Date = .now, commit: (() throws -> Void)? = nil) throws {
        guard task.type == .task else { throw WorkflowError.invalid("请选择任务") }
        let before = RecordState(task)
        updateStatus(task, status: status, now: now)
        try LocalMutation.save(in: context, originals: [(task,before)], commit: commit)
    }
    static func updateStatus(_ task: Record, status: String, now: Date) {
        if task.status != status {
            task.completedAt = status == "已完成" ? now : nil
            task.status=status; task.modified=now
        }
    }
}

enum SessionClock {
    static func key(_ segment: Record) -> UUID { segment.sessionID ?? segment.id }
    static func isRunning(_ record: Record) -> Bool { record.type == .actual && !record.archived && record.start != nil && record.end == nil }
    static func isPaused(_ record: Record) -> Bool { record.type == .actual && !record.archived && record.start != nil && record.end != nil && record.status == "暂停" }
    static func elapsed(_ segment: Record, records: [Record], now: Date) -> TimeInterval {
        let spans=records.filter { $0.type == .actual && !$0.archived && key($0) == key(segment) }.compactMap { r -> TimeSpan? in
            guard let start=r.start, (r.end ?? now) > start else { return nil }
            return TimeSpan(start:start,end:r.end ?? now)
        }
        guard let start=spans.map(\.start).min(), let end=spans.map(\.end).max() else { return 0 }
        return CoreLogic.minutes(spans,in:DateInterval(start:start,end:end))*60
    }
    static func remaining(_ segment: Record, records: [Record], now: Date) -> TimeInterval {
        Double(segment.estimate) * 60 - elapsed(segment, records: records, now: now)
    }
    struct NotificationPlan: Equatable {
        let id: String; let title: String; let deadline: Date
    }
    static func notifications(records: [Record], now: Date) -> [NotificationPlan] {
        let running = records.filter(isRunning)
        // Multiple running segments are a visible conflict, never duplicate alerts.
        guard running.count == 1, let segment = running.first else { return [] }
        let seconds = remaining(segment, records: records, now: now)
        guard seconds > 0 else { return [] }
        return [NotificationPlan(id: "PersonalOS.timer.\(key(segment).uuidString)", title: segment.text, deadline: now.addingTimeInterval(seconds))]
    }
}

@MainActor enum LocalTimer {
    static func begin(_ task: Record, in context: ModelContext, now: Date = .now, commit: (() throws -> Void)? = nil) throws -> Record {
        let records = try context.fetch(FetchDescriptor<Record>())
        guard task.type == .task && !task.archived && !["已完成","取消"].contains(task.status) else { throw WorkflowError.invalid("该任务不能开始计时") }
        guard !records.contains(where: SessionClock.isRunning) else { throw WorkflowError.invalid("请先暂停或结束当前计时") }
        guard !records.contains(where: { SessionClock.isPaused($0) && $0.taskID == task.id }) else { throw WorkflowError.invalid("该任务已有暂停记录，请继续计时") }
        let before = RecordState(task)
        let segment = Record(.actual, text: task.text)
        segment.taskID=task.id; segment.categoryID=task.categoryID; segment.projectID=task.projectID; segment.goalID=task.goalID
        segment.sessionID=UUID(); segment.estimate=max(1,task.estimate); segment.start=now; segment.created=now; segment.modified=now; segment.status="进行中"
        context.insert(segment); LocalRecords.updateStatus(task, status:"进行中", now:now)
        try LocalMutation.save(in: context, originals:[(task,before)], inserted:[segment], commit:commit)
        return segment
    }
    static func pause(_ segment: Record, in context: ModelContext, now: Date = .now, commit: (() throws -> Void)? = nil) throws {
        guard SessionClock.isRunning(segment), let start=segment.start, now >= start else { throw WorkflowError.invalid("当前记录不能暂停，或系统时间早于开始时间") }
        let task = try context.fetch(FetchDescriptor<Record>()).first { $0.id == segment.taskID && $0.type == .task }
        var originals=[(segment,RecordState(segment))]
        if let task { originals.append((task,RecordState(task))) }
        segment.sessionID=SessionClock.key(segment); segment.end=now; segment.status="暂停"; segment.modified=now
        if let task, !["已完成","取消"].contains(task.status) { LocalRecords.updateStatus(task,status:"暂停",now:now) }
        try LocalMutation.save(in:context,originals:originals,commit:commit)
    }
    static func resume(_ segment: Record, in context: ModelContext, now: Date = .now, commit: (() throws -> Void)? = nil) throws -> Record {
        let records = try context.fetch(FetchDescriptor<Record>())
        guard SessionClock.isPaused(segment), let end=segment.end, now >= end else { throw WorkflowError.invalid("当前记录不能继续，或系统时间早于暂停时间") }
        guard !records.contains(where: SessionClock.isRunning) else { throw WorkflowError.invalid("请先暂停或结束当前计时") }
        let task = records.first { $0.id == segment.taskID && $0.type == .task }
        var originals=[(segment,RecordState(segment))]
        if let task { originals.append((task,RecordState(task))) }
        let next=Record(.actual,text:segment.text)
        RecordState(segment).restore(next)
        next.sessionID=SessionClock.key(segment); next.start=now; next.end=nil; next.status="进行中"; next.created=now; next.modified=now
        segment.sessionID=SessionClock.key(segment); segment.status="已记录"; segment.modified=now
        context.insert(next)
        if let task, !["已完成","取消"].contains(task.status) { LocalRecords.updateStatus(task,status:"进行中",now:now) }
        try LocalMutation.save(in:context,originals:originals,inserted:[next],commit:commit)
        return next
    }
    static func extend(_ segment: Record, minutes: Int = 15, in context: ModelContext, now: Date = .now, commit: (() throws -> Void)? = nil) throws {
        guard (SessionClock.isRunning(segment) || SessionClock.isPaused(segment)), minutes > 0, segment.estimate <= 10080-minutes else { throw WorkflowError.invalid("只能延长进行中或暂停的计时，最多七天") }
        let before=RecordState(segment)
        segment.estimate += minutes; segment.modified=now
        try LocalMutation.save(in:context,originals:[(segment,before)],commit:commit)
    }
    static func finish(_ segment: Record, completeTask: Bool = false, in context: ModelContext, now: Date = .now, commit: (() throws -> Void)? = nil) throws {
        guard SessionClock.isRunning(segment) || SessionClock.isPaused(segment), let start=segment.start, now >= start else { throw WorkflowError.invalid("当前记录已经结束或时间无效") }
        let task = try context.fetch(FetchDescriptor<Record>()).first { $0.id == segment.taskID && $0.type == .task }
        var originals=[(segment,RecordState(segment))]
        if let task { originals.append((task,RecordState(task))) }
        if segment.end == nil { segment.end=now }
        segment.status="已记录"; segment.modified=now
        if let task {
            if completeTask { LocalRecords.updateStatus(task,status:"已完成",now:now) }
            else if task.status == "进行中" { LocalRecords.updateStatus(task,status:"暂停",now:now) }
        }
        try LocalMutation.save(in:context,originals:originals,commit:commit)
    }
}
