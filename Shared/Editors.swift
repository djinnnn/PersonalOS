import SwiftUI
import SwiftData
import PersonalCore

struct RecordEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let kind: Kind
    let item: Record?
    let categories: [Category]
    let records: [Record]
    let isDraft: Bool
    @State private var draft: RecordState
    @State private var hasDue: Bool
    @State private var error = ""
    @State private var showClassification = false
    @State private var customColor: Bool

    init(kind: Kind, item: Record?, categories: [Category], records: [Record], isDraft: Bool = false) {
        self.kind=kind; self.item=item; self.categories=categories; self.records=records; self.isDraft=isDraft
        var state = RecordState(item ?? Record(kind, text: ""))
        if item == nil && (kind == .plan || kind == .actual) {
            state.start = .now; state.end = Date.now.addingTimeInterval(3600)
            state.status = kind == .actual ? "已记录" : "已计划"
        }
        _draft=State(initialValue:state)
        _hasDue=State(initialValue: item?.due != nil || (item == nil && kind == .task))
        _customColor=State(initialValue: !(item?.colorHex ?? "").isEmpty)
    }
    private var timed: Bool { kind == .plan || kind == .actual }
    private var readOnly: Bool { kind == .planRevision || (item.map(SessionClock.isRunning) ?? false) }
    private func date(_ key: WritableKeyPath<RecordState, Date?>) -> Binding<Date> {
        Binding(get: { draft[keyPath:key] ?? .now }, set: { draft[keyPath:key]=$0 })
    }
    var body: some View {
        NavigationStack {
            Form {
                if readOnly {
                    Text(kind == .planRevision ? "历史计划版本只读，原计划与实际记录各自保留。" : "计时进行中。请从计时区暂停或结束，再修正实际时段。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section(kind == .inbox ? "原文（不可修改）" : "内容") {
                    if kind == .inbox || readOnly {
                        Text(draft.text).textSelection(.enabled).accessibilityIdentifier("record.original")
                    } else { TextField("名称 / 内容",text:$draft.text,axis:.vertical).accessibilityIdentifier("record.title") }
                    TextField("补充说明（独立于原文）",text:$draft.detail,axis:.vertical)
                        .accessibilityIdentifier("record.detail").disabled(readOnly)
                    if kind == .inbox, item != nil {
                        Button("本地 / JSON 分类") { showClassification=true }.accessibilityIdentifier("record.classify")
                    }
                }
                Section("分类及关联") {
                    Picker("分类",selection:$draft.categoryID) {
                        Text("未分类").tag(UUID?.none)
                        ForEach(categories.filter { !$0.archived || $0.id == draft.categoryID }) { c in
                            Text(c.name + (c.archived ? "（已归档）" : "")).tag(Optional(c.id))
                        }
                    }.accessibilityIdentifier("record.category")
                    if kind != .project {
                        Picker("项目",selection:$draft.projectID) {
                            Text("无").tag(UUID?.none)
                            ForEach(records.filter { $0.type == .project && (!$0.archived || $0.id == draft.projectID) }) { Text($0.text).tag(Optional($0.id)) }
                        }
                    }
                    if kind != .goal {
                        Picker("长期目标",selection:$draft.goalID) {
                            Text("无").tag(UUID?.none)
                            ForEach(records.filter { $0.type == .goal && (!$0.archived || $0.id == draft.goalID) }) { Text($0.text).tag(Optional($0.id)) }
                        }
                    }
                    TextField("标签（逗号分隔）",text:$draft.tags).accessibilityIdentifier("record.tags")
                    TextField("Notion HTTPS 链接",text:$draft.notionURL)
                    if kind == .project {
                        Toggle("自定义项目颜色",isOn:$customColor)
                        if customColor { TextField("项目 HEX 颜色",text:$draft.colorHex).accessibilityIdentifier("record.color") }
                        else { Text("跟随所属分类的颜色").font(.caption) }
                    }
                }.disabled(readOnly)
                if timed || kind == .planRevision {
                    Section("时间段") {
                        Picker("关联任务",selection:$draft.taskID) {
                            Text("无").tag(UUID?.none)
                            ForEach(records.filter { $0.type == .task }) { Text($0.text).tag(Optional($0.id)) }
                        }
                        DatePicker("开始",selection:date(\.start)).accessibilityIdentifier("record.start")
                        if draft.end != nil { DatePicker("结束",selection:date(\.end)).accessibilityIdentifier("record.end") }
                        Text(kind == .actual ? "仅修改实际记录，不改变计划或任务完成状态。" : "修改计划会保留原版本，不覆盖实际记录。")
                            .font(.caption).foregroundStyle(.secondary)
                    }.disabled(readOnly)
                }
                if [.task,.goal,.project].contains(kind) {
                    Section("计划") {
                        Toggle("截止日期",isOn:$hasDue)
                        if hasDue { DatePicker("截止",selection:date(\.due)) }
                        Picker("状态",selection:$draft.status) {
                            ForEach(["待安排","已计划","进行中","暂停","已完成","延期","取消"],id:\.self) { Text($0) }
                        }.accessibilityIdentifier("record.status")
                        if kind == .task { Stepper("预计 \(draft.estimate) 分钟",value:$draft.estimate,in:1...10080,step:5) }
                        if let completed=draft.completedAt { Text("完成于 \(completed.formatted())").font(.caption) }
                    }
                }
                if kind == .plan, let item {
                    let history = records.filter { $0.type == .planRevision && $0.sourceID == item.id }.sorted { $0.created > $1.created }
                    Section("计划历史（只读）") {
                        if history.isEmpty { Text("尚未修改过计划").font(.caption) }
                        ForEach(history) { previous in
                            VStack(alignment:.leading) {
                                Text(previous.text).accessibilityIdentifier("plan.history.title")
                                if let start=previous.start, let end=previous.end {
                                    Text("\(start.formatted()) → \(end.formatted())").font(.caption)
                                }
                                Text("预计 \(previous.estimate) 分钟 · \(previous.status)").font(.caption)
                            }
                        }
                    }
                }
                if item != nil && !isDraft && !readOnly { Toggle("归档（不删除原文）",isOn:$draft.archived) }
                if !error.isEmpty { Text(error).foregroundStyle(.red).accessibilityIdentifier("record.error") }
            }
            .navigationTitle(readOnly ? "查看\(kind.title)" : (item == nil || isDraft ? "新增\(kind.title)" : "编辑\(kind.title)"))
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("保存") { save() }.disabled(readOnly || draft.text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }
            }
        }.frame(minWidth:330,minHeight:420)
        .sheet(isPresented:$showClassification,onDismiss:{
            if let item { draft.categoryID=item.categoryID; draft.projectID=item.projectID; draft.goalID=item.goalID; draft.tags=item.tags; draft.modified=item.modified }
        }) {
            if let item { ClassificationBridge(item:item,categories:categories,records:records) }
        }
    }
    private func save() {
        var value=draft
        value.due = hasDue ? (draft.due ?? .now) : nil
        if kind == .project && !customColor { value.colorHex="" }
        do { _ = try LocalRecords.save(value,item:item,isDraft:isDraft,in:context); dismiss() }
        catch { self.error="保存失败：\(error.localizedDescription)" }
    }
}

struct CategoryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let categories: [Category]
    @State private var name=""
    @State private var hex="#779AC8"
    @State private var parent: UUID?
    @State private var selected: Category?
    @State private var archive=false
    @State private var inherits=true
    @State private var message=""
    private let colors=["#779AC8","#AA92C4","#7BAF98","#D6AF76","#D88D98","#A4ADB9","#78B8C2","#CB936E","#8F9D70","#B7A4CF"]
    var body: some View {
        NavigationStack {
            Form {
                Section("现有分类 · 点选编辑") {
                    ForEach(categories) { c in
                        Button {
                            selected=c; name=c.name; hex=c.hex; parent=c.parentID; archive=c.archived; inherits=c.inheritsParentColor; message=""
                        } label: {
                            HStack {
                                RoundedRectangle(cornerRadius:4).fill(Color(hex:CategoryRules.hex(c.id,in:categories))).frame(width:18,height:18)
                                Text(c.name); Spacer()
                                Text(c.archived ? "已归档" : CategoryRules.hex(c.id,in:categories)).font(.caption).foregroundStyle(.secondary)
                            }
                        }.accessibilityIdentifier("category.row.\(c.name)")
                    }
                }
                Section(selected == nil ? "新增分类" : "编辑分类") {
                    TextField("名称",text:$name).accessibilityIdentifier("category.name")
                    Picker("父分类",selection:$parent) {
                        Text("无（一级）").tag(UUID?.none)
                        ForEach(categories.filter { (!$0.archived || $0.id == parent) && !CategoryRules.makesCycle(parent:$0.id,itemID:selected?.id,categories:categories) }) { Text($0.name).tag(Optional($0.id)) }
                    }.accessibilityIdentifier("category.parent")
                    if parent != nil { Toggle("跟随父分类颜色",isOn:$inherits).accessibilityIdentifier("category.inherits") }
                    if parent == nil || !inherits {
                        TextField("HEX 颜色，例如 #779AC8",text:$hex).accessibilityIdentifier("category.hex")
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:5)) {
                            ForEach(colors,id:\.self) { color in
                                Button { hex=color } label: { RoundedRectangle(cornerRadius:5).fill(Color(hex:color)).frame(height:24) }.buttonStyle(.plain)
                            }
                        }
                    } else { Text("当前颜色 \(CategoryRules.hex(parent,in:categories))").font(.caption) }
                    if selected != nil { Toggle("归档",isOn:$archive).accessibilityIdentifier("category.archive") }
                    HStack {
                        Button("新建") { reset() }; Spacer()
                        Button("保存分类") { save() }.buttonStyle(.borderedProminent).accessibilityIdentifier("category.save")
                    }
                    if !message.isEmpty { Text(message).font(.caption).accessibilityIdentifier("category.message") }
                }
            }.navigationTitle("自定义分类").toolbar { Button("关闭") { dismiss() } }
        }.frame(minWidth:330,minHeight:420)
    }
    private func reset() { selected=nil; name=""; hex="#779AC8"; parent=nil; archive=false; inherits=true }
    private func save() {
        do {
            _ = try LocalCategories.save(item:selected,name:name,hex:hex,parent:parent,inherits:inherits,archived:archive,in:context)
            reset(); message="分类已保存；历史记录的关联保持不变"
        } catch { message="保存失败：\(error.localizedDescription)" }
    }
}
