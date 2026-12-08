import XCTest
import SwiftData

@MainActor final class OriginalCaptureTests: XCTestCase {
    private func container(at url: URL? = nil) throws -> ModelContainer {
        let schema = Schema([Record.self, Category.self])
        let config: ModelConfiguration
        if let url { config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none) }
        else { config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none) }
        return try ModelContainer(for: schema, configurations: [config])
    }

    func testOriginalSurvivesDiskReopenVerbatim() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("capture.store")
        let raw = "  科研想法，不一定是任务。\n第二行\t🍃 e\u{301}\n  "
        let id: UUID = try autoreleasepool {
            let store = try container(at: url)
            let context = ModelContext(store)
            context.autosaveEnabled = false
            let category = Category(name: "科研", hex: "#779AC8")
            context.insert(category)
            let record = try OriginalCapture.save(raw, categories: [category], in: context)
            XCTAssertEqual(record.categoryID, category.id)
            XCTAssertEqual(record.type, .inbox)
            return record.id
        }
        let reopened = try container(at: url)
        let rows = try ModelContext(reopened).fetch(FetchDescriptor<Record>())
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.id, id)
        XCTAssertEqual(rows.first.map { Array($0.text.utf8) }, Array(raw.utf8))
    }

    func testFailedSaveCanRetryWithoutDuplicateOrLostUnrelatedChanges() throws {
        enum Failure: Error { case diskFull }
        let store = try container()
        let context = ModelContext(store)
        context.autosaveEnabled = false
        let goal = Record(.goal, text: "Existing goal")
        context.insert(goal)
        try context.save()
        goal.detail = "Unrelated pending edit"
        let raw = "  Retry me\n"
        XCTAssertThrowsError(try OriginalCapture.save(raw, categories: [], in: context, commit: { throw Failure.diskFull }))
        let saved = try OriginalCapture.save(raw, categories: [], in: context)
        let records = try context.fetch(FetchDescriptor<Record>())
        XCTAssertEqual(records.filter { $0.type == .inbox }.count, 1)
        XCTAssertEqual(saved.text, raw)
        XCTAssertEqual(goal.detail, "Unrelated pending edit")
    }

    func testAmbiguousCaptureStaysUnclassifiedAndDoesNotCreateTasks() throws {
        let store = try container()
        let context = ModelContext(store)
        let categories = [Category(name: "科研", hex: "#779AC8"), Category(name: "生活", hex: "#7BAF98")]
        for category in categories { context.insert(category) }
        let record = try OriginalCapture.save("科研与生活的想法", categories: categories, in: context)
        XCTAssertNil(record.categoryID)
        XCTAssertEqual(record.type, .inbox)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Record>()), 1)
    }

    func testWhitespaceOnlyCaptureDoesNotInsert() throws {
        let store = try container()
        let context = ModelContext(store)
        XCTAssertThrowsError(try OriginalCapture.save(" \n\t ", categories: [], in: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Record>()), 0)
    }
}
