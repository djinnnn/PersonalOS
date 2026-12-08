import Foundation
import SwiftData

// A separate executable compiles the exact original unversioned model, so the
// migration test opens a real legacy store, not a store created by today's schema.
@main @MainActor struct SeedLegacyStore {
    static func main() throws {
        let url=URL(fileURLWithPath:CommandLine.arguments[1])
        let schema=Schema([Record.self,Category.self])
        let store=try ModelContainer(for:schema,configurations:[ModelConfiguration(schema:schema,url:url,cloudKitDatabase:.none)])
        let context=ModelContext(store)
        let parent=Category(name:"Legacy parent",hex:"#112233")
        let child=Category(name:"Legacy child",hex:"#778899",parentID:parent.id)
        let raw=Record(.inbox,text:"  旧原文\n🍃 保留空白  ")
        raw.id=UUID(uuidString:"00000000-0000-0000-0000-000000000001")!; raw.categoryID=child.id
        let task=Record(.task,text:"Legacy completed task"); task.status="已完成"
        task.id=UUID(uuidString:"00000000-0000-0000-0000-000000000002")!
        let plan=Record(.plan,text:"Legacy plan"); plan.start=Date(timeIntervalSince1970:1000); plan.end=Date(timeIntervalSince1970:4600)
        plan.taskID=task.id; plan.estimate=60
        let active=Record(.actual,text:"Legacy timer"); active.start=Date(timeIntervalSince1970:1000); active.status="进行中"
        context.insert(parent); context.insert(child)
        for record in [raw,task,plan,active] { context.insert(record) }
        try context.save()
    }
}
