import SwiftUI

private enum PlanListScope: String, CaseIterable, Identifiable {
    case open = "Open"
    case taught = "Taught"
    case all = "All"

    var id: String { rawValue }
}

struct PlansView: View {
    @EnvironmentObject private var store: DataStore
    @State private var showCreate = false
    @State private var editing: LessonPlan?
    @State private var query = ""
    @State private var subjectFilter: Subject?
    @State private var revisionOnly = false
    @State private var listScope: PlanListScope = .open

    private var visiblePlans: [LessonPlan] {
        store.plansByReminder.filter { plan in
            switch listScope {
            case .open:
                if plan.isCompleted { return false }
            case .taught:
                if !plan.isCompleted { return false }
            case .all:
                break
            }
            if revisionOnly, !plan.needsRevision { return false }
            if let subjectFilter, store.resolvedSubject(for: plan) != subjectFilter { return false }
            let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if needle.isEmpty { return true }
            return RosterFilter.matches(query, title: plan.title, tags: plan.tags)
                || plan.description.lowercased().contains(needle.lowercased())
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if !store.activePlans.isEmpty {
                if !store.todayOpenPlans.isEmpty {
                    todaySection
                }
                WeekAgendaView(plans: store.openPlans) { plan in
                    editing = plan
                }
                RosterSearchBar(query: $query, subject: $subjectFilter)
                filterRow
            }

            if store.activePlans.isEmpty {
                Spacer(minLength: 20)
                EmptyPlaceholder(
                    title: "Start creating your first lesson plan today!",
                    symbol: "doc.text",
                    hint: "A full plan keeps the reminder on this device only."
                )
                Spacer()
            } else if visiblePlans.isEmpty {
                Spacer(minLength: 20)
                EmptyPlaceholder(
                    title: emptyTitle,
                    symbol: "magnifyingglass",
                    hint: emptyHint
                )
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(visiblePlans) { plan in
                            Button {
                                editing = plan
                            } label: {
                                planRow(plan)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    editing = plan
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                Button {
                                    store.setPlanCompleted(plan, completed: !plan.isCompleted)
                                } label: {
                                    Label(
                                        plan.isCompleted ? "Reopen" : "Mark taught",
                                        systemImage: plan.isCompleted ? "arrow.uturn.backward" : "checkmark.circle"
                                    )
                                }
                                Button {
                                    store.duplicatePlan(plan)
                                } label: {
                                    Label("Duplicate", systemImage: "plus.square.on.square")
                                }
                                Button(role: .destructive) {
                                    store.archivePlan(plan)
                                } label: {
                                    Label("Archive", systemImage: "archivebox")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .addInkButton { showCreate = true }
        .sheet(isPresented: $showCreate) {
            PlanEditorView(plan: nil, onClose: { showCreate = false })
                .environmentObject(store)
        }
        .sheet(item: $editing) { plan in
            PlanEditorView(plan: plan, onClose: { editing = nil })
                .environmentObject(store)
        }
    }

    private var emptyTitle: String {
        if listScope == .open, store.openPlans.isEmpty {
            return "No open plans"
        }
        return "No matches"
    }

    private var emptyHint: String {
        if listScope == .open, store.openPlans.isEmpty {
            return "Taught plans stay under the Taught filter."
        }
        return "Try another subject or clear the search."
    }

    private var filterRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ForEach(PlanListScope.allCases) { scope in
                    Button {
                        listScope = scope
                    } label: {
                        Text(scope.rawValue)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(Color("AppTextPrimary"))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(listScope == scope ? Color("AppPrimary") : Color("AppSurface"))
                            .overlay(Rectangle().stroke(Color("AppPrimary"), lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Button {
                revisionOnly.toggle()
            } label: {
                Text(revisionOnly ? "Showing revision only" : "Needs revision")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(Color("AppTextPrimary"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(revisionOnly ? Color("AppPrimary") : Color("AppSurface"))
                    .overlay(Rectangle().stroke(Color("AppPrimary"), lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Today")
                .roundedTitle(17, weight: .semibold)
                .foregroundColor(Color("AppTextPrimary"))
            Text("Open reminders for today and anything still unfinished.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(Color("AppTextSecondary"))

            ForEach(store.todayOpenPlans.prefix(3)) { plan in
                HStack(alignment: .center, spacing: 10) {
                    Button {
                        editing = plan
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(plan.title)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(Color("AppTextPrimary"))
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                UrgencyStamp(urgency: plan.urgency)
                                Text(DateDisplay.inked(plan.reminderDate))
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundColor(Color("AppTextSecondary"))
                                if let linked = plan.linkedLessonId, let lesson = store.lesson(id: linked) {
                                    Text(lesson.title)
                                        .font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundColor(Color("AppTextSecondary"))
                                        .lineLimit(1)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.setPlanCompleted(plan, completed: true)
                    } label: {
                        Text("Taught")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(Color("AppTextPrimary"))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color("AppPrimary"))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(Color("AppSurface").opacity(0.92))
                .overlay(
                    Rectangle()
                        .fill(UrgencyStamp.color(plan.urgency))
                        .frame(width: 3),
                    alignment: .leading
                )
            }

            if store.todayOpenPlans.count > 3 {
                Text("\(store.todayOpenPlans.count - 3) more open plans below")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(Color("AppTextSecondary"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private func planRow(_ plan: LessonPlan) -> some View {
        LayeredSurface {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(plan.title)
                        .roundedTitle(17, weight: .semibold)
                        .foregroundColor(Color("AppTextPrimary"))
                    Spacer()
                    HStack(spacing: 6) {
                        if plan.isCompleted {
                            Text("Taught")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(Color("AppTextPrimary"))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color("AppAccent"))
                        } else {
                            UrgencyStamp(urgency: plan.urgency)
                        }
                        if plan.needsRevision {
                            Text("Revise")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(Color("AppTextPrimary"))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color("AppPrimary"))
                        }
                    }
                }
                if !plan.description.isEmpty {
                    Text(plan.description)
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundColor(Color("AppTextSecondary"))
                        .lineLimit(3)
                }
                HStack(spacing: 8) {
                    SubjectChip(subject: store.resolvedSubject(for: plan))
                    if let linked = plan.linkedLessonId, let lesson = store.lesson(id: linked) {
                        TagChip(label: "→ \(lesson.title)")
                    }
                }
                Text("Local mark · \(DateDisplay.inked(plan.reminderDate))")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(Color("AppTextSecondary"))
                if let progress = plan.checklistProgress {
                    Text(progress)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(Color("AppTextPrimary"))
                }
                if !plan.tags.isEmpty {
                    FlowTags(tags: plan.tags)
                }
            }
        }
        .overlay(
            Rectangle()
                .fill(plan.isCompleted ? Color("AppAccent") : UrgencyStamp.color(plan.urgency))
                .frame(width: 4),
            alignment: .leading
        )
        .opacity(plan.isCompleted ? 0.78 : 1)
    }
}
