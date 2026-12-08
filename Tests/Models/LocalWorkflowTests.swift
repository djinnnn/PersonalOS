import XCTest
import SwiftData
import PersonalCore

@MainActor final class LocalWorkflowTests: XCTestCase {
    enum Failure: Error { case diskFull }
    private func makeStore(_ url: URL? = nil) throws -> ModelContainer {
        let schema=Schema([Record.self,Category.self])
        let config = url.map { ModelConfiguration(schema:schema,url:$0,cloudKitDatabase:.none) }
            ?? ModelConfiguration(schema:schema,isStoredInMemoryOnly:true,cloudKitDatabase:.none)
        return try ModelContainer(for:schema,configurations:[config])
    }
    private func rows(_ context: ModelContext) throws -> [Record] { try context.fetch(FetchDescriptor<Record>()) }
    private func task(_ context: ModelContext) throws -> Record {
        let task=Record(.task,text:"Work"); task.estimate=60; context.insert(task); try context.save(); return task
    }
    private let time=Date(timeIntervalSince1970:100000)

    func testCategoryInheritanceOverridesAndArchiveKeepReferences() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let parent=try LocalCategories.save(item:nil,name:" Research ",hex:"#112233",parent:nil,inherits:false,archived:false,in:context)
        let child=try LocalCategories.save(item:nil,name:"Paper",hex:"#778899",parent:parent.id,inherits:true,archived:false,in:context)
        let explicit=try LocalCategories.save(item:nil,name:"Explicit",hex:"#AABBCC",parent:parent.id,inherits:false,archived:false,in:context)
        let source=try OriginalCapture.save("Paper original",categories:[parent,child,explicit],in:context)
        let project=Record(.project,text:"Project"); project.categoryID=child.id; context.insert(project)
        let linked=Record(.task,text:"Linked"); linked.projectID=project.id; context.insert(linked); try context.save()
        let id=parent.id
        _ = try LocalCategories.save(item:parent,name:"Research renamed",hex:"#445566",parent:nil,inherits:false,archived:true,in:context)
        let categories=try context.fetch(FetchDescriptor<Category>())
        XCTAssertEqual(parent.id,id); XCTAssertEqual(source.categoryID,child.id)
        XCTAssertEqual(CategoryRules.hex(child.id,in:categories),"#445566")
        XCTAssertEqual(CategoryRules.hex(explicit.id,in:categories),"#AABBCC")
        XCTAssertEqual(CategoryRules.color(for:linked,categories:categories,records:[project,linked]),"#445566")
        project.colorHex="#ABCDEF"
        XCTAssertEqual(CategoryRules.color(for:linked,categories:categories,records:[project,linked]),"#ABCDEF")
        linked.categoryID=explicit.id
        XCTAssertEqual(CategoryRules.color(for:linked,categories:categories,records:[project,linked]),"#AABBCC")
        XCTAssertEqual(CategoryRules.color(for:linked,categories:categories,records:[project,linked],byProject:true),"#ABCDEF")
    }

    func testInvalidCategoryAndSaveFailureDoNotMutate() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let a=try LocalCategories.save(item:nil,name:"A",hex:"#112233",parent:nil,inherits:false,archived:false,in:context)
        let b=try LocalCategories.save(item:nil,name:"B",hex:"#445566",parent:a.id,inherits:true,archived:false,in:context)
        XCTAssertThrowsError(try LocalCategories.save(item:a,name:"A",hex:a.hex,parent:b.id,inherits:true,archived:false,in:context))
        XCTAssertThrowsError(try LocalCategories.save(item:nil,name:" a ",hex:a.hex,parent:nil,inherits:false,archived:false,in:context))
        XCTAssertThrowsError(try LocalCategories.save(item:a,name:"Changed",hex:"##112233",parent:nil,inherits:false,archived:false,in:context))
        XCTAssertThrowsError(try LocalCategories.save(item:a,name:"Changed",hex:"#ABCDEF",parent:nil,inherits:false,archived:true,in:context,commit:{throw Failure.diskFull}))
        XCTAssertEqual(a.name,"A"); XCTAssertEqual(a.hex,"#112233"); XCTAssertFalse(a.archived); XCTAssertNil(a.parentID)
    }

    func testClassificationValidationUndoAndFailurePreserveOriginal() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let category=Category(name:"Research",hex:"#123456"); context.insert(category)
        let project=Record(.project,text:"P"); context.insert(project)
        let raw="  Research\n想法，不承诺任务 🍃  "
        let source=try OriginalCapture.save(raw,categories:[],in:context)
        let original=RecordState(source)
        let valid="{\"category_id\":\"\(category.id)\",\"project_id\":\"\(project.id)\",\"goal_id\":null,\"tags\":[\"idea\"]}"
        let metadata=try LocalClassification.decode(valid,categories:[category],records:[project])
        XCTAssertThrowsError(try LocalClassification.decode(valid.replacingOccurrences(of:category.id.uuidString,with:UUID().uuidString),categories:[category],records:[project]))
        XCTAssertThrowsError(try LocalClassification.decode("{\"tags\":[]}",categories:[category],records:[project]))
        XCTAssertThrowsError(try LocalClassification.decode(valid.dropLast()+",\"text\":\"rewrite\"}",categories:[category],records:[project]))
        category.archived=true
        XCTAssertThrowsError(try LocalClassification.decode(valid,categories:[category],records:[project]))
        category.archived=false
        XCTAssertThrowsError(try LocalClassification.apply(metadata,to:source,in:context,commit:{throw Failure.diskFull}))
        XCTAssertEqual(RecordState(source),original)
        let undo=try LocalClassification.apply(metadata,to:source,in:context)
        XCTAssertEqual(source.categoryID,category.id); XCTAssertEqual(source.projectID,project.id)
        XCTAssertEqual(Array(source.text.utf8),Array(raw.utf8)); XCTAssertEqual(source.type,.inbox)
        _ = try LocalClassification.apply(undo,to:source,in:context)
        XCTAssertNil(source.categoryID); XCTAssertEqual(source.tags,"")
        XCTAssertEqual(try rows(context).filter{$0.type == .task}.count,0)
    }

    func testTaskExtractionIsIdempotentAndDoesNotRewriteSource() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let source=try OriginalCapture.save("Idea only",categories:[],in:context)
        let task=try LocalRecords.extractTask(from:source,in:context)
        var edit=RecordState(task); edit.text="User confirmed task"
        _ = try LocalRecords.save(edit,item:task,in:context)
        XCTAssertEqual(try LocalRecords.extractTask(from:source,in:context).id,task.id)
        XCTAssertEqual(source.text,"Idea only"); XCTAssertEqual(task.sourceID,source.id)
        XCTAssertEqual(try rows(context).filter{$0.type == .task}.count,1)
    }

    func testPlanRevisionPreservesAllFieldsAndActualIsIndependent() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let plan=Record(.plan,text:"Baseline"); plan.start=time; plan.end=time.addingTimeInterval(3600)
        plan.due=time.addingTimeInterval(7200); plan.estimate=45; plan.detail="Notes"; plan.status="已计划"; plan.tags="tag"
        plan.notionURL="https://www.notion.so/example"; context.insert(plan); try context.save()
        let before=RecordState(plan)
        var edit=before; edit.start=time.addingTimeInterval(1800); edit.end=time.addingTimeInterval(5400); edit.text="Revised"
        _ = try LocalRecords.save(edit,item:plan,in:context,now:time.addingTimeInterval(60))
        let revision=try XCTUnwrap(rows(context).first{$0.type == .planRevision})
        var expected=before; expected.kind=Kind.planRevision.rawValue; expected.sourceID=plan.id; expected.created=time.addingTimeInterval(60)
        XCTAssertEqual(RecordState(revision),expected)
        _ = try LocalRecords.save(RecordState(plan),item:plan,in:context)
        XCTAssertEqual(try rows(context).filter{$0.type == .planRevision}.count,1)
        let actual=Record(.actual,text:"Actual"); actual.start=time; actual.end=time.addingTimeInterval(600)
        context.insert(actual); try context.save()
        let planState=RecordState(plan)
        var actualEdit=RecordState(actual); actualEdit.end=time.addingTimeInterval(900)
        _ = try LocalRecords.save(actualEdit,item:actual,in:context)
        XCTAssertEqual(RecordState(plan),planState)
        XCTAssertEqual(try rows(context).filter{$0.type == .planRevision}.count,1)
        XCTAssertThrowsError(try LocalRecords.save(RecordState(revision),item:revision,in:context))
    }

    func testFailedOrInvalidPlanEditKeepsBaselineAndNoExtraRevision() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let plan=Record(.plan,text:"Plan"); plan.start=time; plan.end=time.addingTimeInterval(60); context.insert(plan); try context.save()
        let before=RecordState(plan)
        var edit=before; edit.text="Changed"
        XCTAssertThrowsError(try LocalRecords.save(edit,item:plan,in:context,commit:{throw Failure.diskFull}))
        XCTAssertEqual(RecordState(plan),before)
        XCTAssertEqual(try rows(context).filter{$0.type == .planRevision}.count,0)
        edit.end=time.addingTimeInterval(-1)
        XCTAssertThrowsError(try LocalRecords.save(edit,item:plan,in:context))
        XCTAssertEqual(RecordState(plan),before)
    }

    func testNewDraftCanRetryAfterSaveFailure() throws {
        let store=try makeStore(); let context=ModelContext(store)
        let plan=Record(.plan,text:"Draft"); plan.start=time; plan.end=time.addingTimeInterval(60)
        let draft=RecordState(plan)
        XCTAssertThrowsError(try LocalRecords.save(draft,item:plan,isDraft:true,in:context,commit:{throw Failure.diskFull}))
        _ = try LocalRecords.save(draft,item:plan,isDraft:true,in:context)
        XCTAssertEqual(try rows(context).filter{$0.type == .plan}.count,1)
        XCTAssertEqual(try rows(context).filter{$0.type == .planRevision}.count,0)
    }

    func testPauseResumeExtendAndFinishExcludePauseAndLeavePlanAndTaskEstimate() throws {
        let store=try makeStore(); let context=ModelContext(store); let task=try task(context)
        let plan=Record(.plan,text:"Planned"); plan.taskID=task.id; plan.start=time; plan.end=time.addingTimeInterval(3600)
        context.insert(plan); try context.save(); let baseline=RecordState(plan)
        let first=try LocalTimer.begin(task,in:context,now:time)
        try LocalTimer.pause(first,in:context,now:time.addingTimeInterval(600))
        XCTAssertEqual(SessionClock.elapsed(first,records:try rows(context),now:time.addingTimeInterval(4200)),600)
        let second=try LocalTimer.resume(first,in:context,now:time.addingTimeInterval(4200))
        try LocalTimer.extend(second,in:context,now:time.addingTimeInterval(4300))
        try LocalTimer.finish(second,in:context,now:time.addingTimeInterval(4500))
        XCTAssertEqual(SessionClock.elapsed(second,records:try rows(context),now:time.addingTimeInterval(9000)),900)
        XCTAssertEqual(first.end,time.addingTimeInterval(600)); XCTAssertEqual(second.start,time.addingTimeInterval(4200))
        XCTAssertEqual(first.sessionID,second.sessionID); XCTAssertEqual(second.estimate,75); XCTAssertEqual(task.estimate,60)
        XCTAssertNil(task.completedAt); XCTAssertNotEqual(task.status,"已完成"); XCTAssertEqual(RecordState(plan),baseline)
        XCTAssertThrowsError(try LocalTimer.finish(second,in:context,now:time.addingTimeInterval(6000)))
        let another=try LocalTimer.begin(task,in:context,now:time.addingTimeInterval(6000))
        XCTAssertNotEqual(another.sessionID,second.sessionID)
    }

    func testNoConcurrentLocalTimersAndPausedTaskCanSwitch() throws {
        let store=try makeStore(); let context=ModelContext(store); let task=try task(context)
        let other=Record(.task,text:"Other"); context.insert(other); try context.save()
        let first=try LocalTimer.begin(task,in:context,now:time)
        XCTAssertThrowsError(try LocalTimer.begin(other,in:context,now:time))
        try LocalTimer.pause(first,in:context,now:time.addingTimeInterval(1))
        XCTAssertThrowsError(try LocalTimer.begin(task,in:context,now:time.addingTimeInterval(2)))
        let second=try LocalTimer.begin(other,in:context,now:time.addingTimeInterval(2))
        XCTAssertThrowsError(try LocalTimer.resume(first,in:context,now:time.addingTimeInterval(3)))
        try LocalTimer.finish(second,in:context,now:time.addingTimeInterval(4))
        _ = try LocalTimer.resume(first,in:context,now:time.addingTimeInterval(5))
        XCTAssertEqual(try rows(context).filter(SessionClock.isRunning).count,1)
    }

    func testTimerFailureRollsBackEveryTouchedRecord() throws {
        let store=try makeStore(); let context=ModelContext(store); let task=try task(context)
        XCTAssertThrowsError(try LocalTimer.begin(task,in:context,now:time,commit:{throw Failure.diskFull}))
        XCTAssertEqual(task.status,"待安排"); XCTAssertEqual(try rows(context).filter{$0.type == .actual}.count,0)
        let active=try LocalTimer.begin(task,in:context,now:time)
        XCTAssertThrowsError(try LocalTimer.pause(active,in:context,now:time.addingTimeInterval(60),commit:{throw Failure.diskFull}))
        XCTAssertTrue(SessionClock.isRunning(active)); XCTAssertEqual(task.status,"进行中")
        XCTAssertThrowsError(try LocalTimer.finish(active,completeTask:true,in:context,now:time.addingTimeInterval(60),commit:{throw Failure.diskFull}))
        XCTAssertNil(task.completedAt); XCTAssertTrue(SessionClock.isRunning(active))
        try LocalTimer.pause(active,in:context,now:time.addingTimeInterval(60))
        XCTAssertThrowsError(try LocalTimer.resume(active,in:context,now:time.addingTimeInterval(120),commit:{throw Failure.diskFull}))
        XCTAssertTrue(SessionClock.isPaused(active)); XCTAssertEqual(try rows(context).filter{$0.type == .actual}.count,1)
        XCTAssertThrowsError(try LocalTimer.extend(active,in:context,commit:{throw Failure.diskFull}))
        XCTAssertEqual(active.estimate,60)
    }

    func testCompleteTaskIsIndependentOfTimerAndTimestampDoesNotDrift() throws {
        let store=try makeStore(); let context=ModelContext(store); let task=try task(context)
        let active=try LocalTimer.begin(task,in:context,now:time)
        try LocalRecords.setTaskStatus(task,status:"已完成",in:context,now:time.addingTimeInterval(60))
        XCTAssertTrue(SessionClock.isRunning(active))
        var metadata=RecordState(task); metadata.detail="Later note"
        _ = try LocalRecords.save(metadata,item:task,in:context,now:time.addingTimeInterval(120))
        XCTAssertEqual(task.completedAt,time.addingTimeInterval(60))
        try LocalTimer.finish(active,in:context,now:time.addingTimeInterval(180))
        XCTAssertEqual(task.status,"已完成"); XCTAssertEqual(task.completedAt,time.addingTimeInterval(60))
        try LocalRecords.setTaskStatus(task,status:"待安排",in:context,now:time.addingTimeInterval(200))
        XCTAssertNil(task.completedAt)
        let next=try LocalTimer.begin(task,in:context,now:time.addingTimeInterval(300))
        try LocalTimer.finish(next,completeTask:true,in:context,now:time.addingTimeInterval(360))
        XCTAssertEqual(task.completedAt,time.addingTimeInterval(360))
    }

    func testActiveRecordCannotBeAccidentallyEndedByEditor() throws {
        let store=try makeStore(); let context=ModelContext(store); let task=try task(context)
        let active=try LocalTimer.begin(task,in:context,now:time)
        var edit=RecordState(active); edit.end=time.addingTimeInterval(3600)
        XCTAssertThrowsError(try LocalRecords.save(edit,item:active,in:context))
        XCTAssertNil(active.end)
    }

    func testNotificationPlanKeepsSessionIdentityAndUsesRemainingBudget() throws {
        let store=try makeStore(); let context=ModelContext(store); let task=try task(context)
        let first=try LocalTimer.begin(task,in:context,now:time)
        let original=try XCTUnwrap(SessionClock.notifications(records:try rows(context),now:time).first)
        try LocalTimer.pause(first,in:context,now:time.addingTimeInterval(600))
        XCTAssertTrue(SessionClock.notifications(records:try rows(context),now:time.addingTimeInterval(600)).isEmpty)
        let second=try LocalTimer.resume(first,in:context,now:time.addingTimeInterval(4200))
        let resumed=try XCTUnwrap(SessionClock.notifications(records:try rows(context),now:time.addingTimeInterval(4500)).first)
        XCTAssertEqual(original.id,resumed.id); XCTAssertEqual(resumed.deadline,time.addingTimeInterval(7200))
        XCTAssertTrue(SessionClock.notifications(records:try rows(context),now:time.addingTimeInterval(7300)).isEmpty)
        try LocalTimer.finish(second,in:context,now:time.addingTimeInterval(4500))
        XCTAssertTrue(SessionClock.notifications(records:try rows(context),now:time.addingTimeInterval(4600)).isEmpty)
    }

    func testPausedSessionPersistsAcrossDiskReopen() throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:folder) }
        let url=folder.appendingPathComponent("session.store")
        let sessionID: UUID = try autoreleasepool {
            let store=try makeStore(url); let context=ModelContext(store); context.autosaveEnabled=false
            let task=try task(context); let first=try LocalTimer.begin(task,in:context,now:time)
            try LocalTimer.pause(first,in:context,now:time.addingTimeInterval(300))
            return SessionClock.key(first)
        }
        let reopened=try makeStore(url); let context=ModelContext(reopened)
        let paused=try XCTUnwrap(rows(context).first(where:SessionClock.isPaused))
        XCTAssertEqual(SessionClock.key(paused),sessionID)
        XCTAssertEqual(SessionClock.elapsed(paused,records:try rows(context),now:time.addingTimeInterval(9000)),300)
        let next=try LocalTimer.resume(paused,in:context,now:time.addingTimeInterval(9000))
        XCTAssertEqual(SessionClock.elapsed(next,records:try rows(context),now:time.addingTimeInterval(9060)),360)
    }

    func testLegacyStoreMigratesWithoutResettingRecordsOrColors() throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:folder) }
        let url=folder.appendingPathComponent("legacy.store")
        let helper=Bundle(for:Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("PersonalOSLegacyStore")
        let process=Process(); process.executableURL=helper; process.arguments=[url.path]
        try process.run(); process.waitUntilExit(); XCTAssertEqual(process.terminationStatus,0)
        let store=try makeStore(url); let context=ModelContext(store)
        let records=try rows(context); let categories=try context.fetch(FetchDescriptor<Category>())
        XCTAssertEqual(records.count,4); XCTAssertEqual(categories.count,2)
        let source=try XCTUnwrap(records.first{$0.type == .inbox})
        XCTAssertEqual(source.id.uuidString,"00000000-0000-0000-0000-000000000001")
        XCTAssertEqual(source.text,"  旧原文\n🍃 保留空白  ")
        let child=try XCTUnwrap(categories.first{$0.name == "Legacy child"})
        XCTAssertFalse(child.inheritsParentColor); XCTAssertEqual(CategoryRules.hex(child.id,in:categories),"#778899")
        let completed=try XCTUnwrap(records.first{$0.type == .task})
        XCTAssertEqual(completed.status,"已完成"); XCTAssertNil(completed.completedAt)
        let active=try XCTUnwrap(records.first(where:SessionClock.isRunning))
        XCTAssertNil(active.sessionID)
        try LocalTimer.pause(active,in:context,now:Date(timeIntervalSince1970:1600))
        let next=try LocalTimer.resume(active,in:context,now:Date(timeIntervalSince1970:2200))
        XCTAssertEqual(SessionClock.elapsed(next,records:try rows(context),now:Date(timeIntervalSince1970:2500)),900)
    }
}
