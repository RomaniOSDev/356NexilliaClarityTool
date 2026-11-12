import Foundation
import Combine

final class PlanEditorViewModel: ObservableObject {
    @Published var title: String
    @Published var descriptionText: String
    @Published var tagsText: String
    @Published var reminderDate: Date
    @Published var needsRevision: Bool
    @Published var subject: Subject
    @Published var linkedLessonId: UUID?

    private let existingId: UUID?
    private let isArchived: Bool
    let isEditing: Bool

    init(plan: LessonPlan?) {
        if let plan {
            existingId = plan.id
            title = plan.title
            descriptionText = plan.description
            tagsText = TagParser.joined(plan.tags)
            reminderDate = plan.reminderDate
            needsRevision = plan.needsRevision
            subject = plan.subject
            linkedLessonId = plan.linkedLessonId
            isArchived = plan.isArchived
            isEditing = true
        } else {
            existingId = nil
            title = ""
            descriptionText = ""
            tagsText = ""
            reminderDate = Date()
            needsRevision = false
            subject = .math
            linkedLessonId = nil
            isArchived = false
            isEditing = false
        }
    }

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Plain-text export of the current draft for Messages / Notes / Mail.
    func shareText(linkedLessonTitle: String? = nil) -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        let tags = TagParser.parse(tagsText)
        let reminder = Self.shareDateFormatter.string(from: reminderDate)

        var lines: [String] = [
            trimmedTitle.isEmpty ? "Untitled plan" : trimmedTitle,
            "Subject: \(subject.rawValue)",
            "Reminder: \(reminder)",
        ]
        if needsRevision {
            lines.append("Needs revision: yes")
        }
        if let linkedLessonTitle, !linkedLessonTitle.isEmpty {
            lines.append("Linked lesson: \(linkedLessonTitle)")
        }
        if !tags.isEmpty {
            lines.append("Tags: \(TagParser.joined(tags))")
        }
        if !body.isEmpty {
            lines.append("")
            lines.append(body)
        }
        return lines.joined(separator: "\n")
    }

    private static let shareDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    func applyLinkedLesson(_ lesson: TaggedLesson?) {
        if let lesson {
            linkedLessonId = lesson.id
            subject = lesson.subject
        } else {
            linkedLessonId = nil
        }
    }

    func applyTemplate(_ template: PlanTemplate) {
        let block = template.fill
        if descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            descriptionText = block
        } else if !descriptionText.contains(block) {
            descriptionText += "\n\n" + block
        }
    }

    func commit(to store: DataStore) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let linked = linkedLessonId, let lesson = store.lesson(id: linked) {
            subject = lesson.subject
        }
        let plan = LessonPlan(
            id: existingId ?? UUID(),
            title: trimmed,
            description: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: TagParser.parse(tagsText),
            reminderDate: reminderDate,
            needsRevision: needsRevision,
            subject: subject,
            linkedLessonId: linkedLessonId,
            isArchived: isArchived
        )
        store.upsertPlan(plan)
    }
}
