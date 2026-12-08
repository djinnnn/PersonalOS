// Frozen pre-Stage-3 schema, compiled only into the migration fixture tool.
// Do not mirror new fields here: the test must create an actual old-format store.
import SwiftUI
import SwiftData
import PersonalCore

enum Kind: String, CaseIterable, Identifiable {
    case inbox, goal, project, task, plan, actual, review, idea, planRevision
    var id: String { rawValue }
    var title: String { switch self { case .inbox: "原始记录"; case .goal: "长期目标"; case .project: "项目"; case .task: "任务"; case .plan: "计划"; case .actual: "实际记录"; case .review: "复盘"; case .idea: "想法"; case .planRevision: "历史计划版本" } }
}
@Model final class Record {
    var id: UUID = UUID()
    var kind: String = "inbox"
    var text: String = ""
    var detail: String = ""
    var created: Date = Date()
    var modified: Date = Date()
    var start: Date? = nil
    var end: Date? = nil
    var due: Date? = nil
    var categoryID: UUID? = nil
    var projectID: UUID? = nil
    var goalID: UUID? = nil
    var sourceID: UUID? = nil
    var taskID: UUID? = nil
    var status: String = "待安排"
    var notionURL: String = ""
    var tags: String = ""
    var estimate: Int = 60
    var archived: Bool = false
    init(_ kind: Kind, text: String) { self.kind = kind.rawValue; self.text = text }
    var type: Kind { Kind(rawValue: kind) ?? .inbox }
    func touch() { modified = Date() }
}
@Model final class Category {
    var id: UUID = UUID()
    var name: String = ""
    var hex: String = "#779AC8"
    var parentID: UUID? = nil
    var archived: Bool = false
    init(name: String, hex: String, parentID: UUID? = nil) { self.name = name; self.hex = hex; self.parentID = parentID }
}
extension Color {
    init(hex: String) {
        let v = UInt32(CoreLogic.normalizedHex(hex)?.dropFirst() ?? "779AC8", radix: 16) ?? 0x779AC8
        self.init(red: Double((v >> 16) & 255)/255, green: Double((v >> 8) & 255)/255, blue: Double(v & 255)/255)
    }
}
func displayColor(_ item: Record, categories: [Category], records: [Record]) -> Color {
    let id = item.categoryID ?? records.first(where: {$0.id == item.projectID})?.categoryID
    return Color(hex: categories.first(where: {$0.id == id})?.hex ?? "#A4ADB9")
}
