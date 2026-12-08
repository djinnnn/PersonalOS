import Foundation
import SwiftData
import PersonalCore

@MainActor enum OriginalCapture {
    enum CaptureError: Error { case emptyInput }

    // Return only after a durable save; callers retain their draft on failure.
    static func save(_ text: String, categories: [Category], in context: ModelContext,
                     commit: (() throws -> Void)? = nil) throws -> Record {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CaptureError.emptyInput
        }
        let record = Record(.inbox, text: text)
        let available = categories.filter { !$0.archived }
        if let name = CoreLogic.candidateCategory(text: text, names: available.map(\.name)) {
            record.categoryID = available.first { $0.name == name }?.id
        }
        context.insert(record)
        do {
            if let commit { try commit() } else { try context.save() }
            return record
        } catch {
            // Remove only this unsuccessful insertion; don't roll back unrelated edits.
            context.delete(record)
            throw error
        }
    }
}
