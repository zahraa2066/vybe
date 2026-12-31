import SwiftUI

/// The default start: tomorrow on the hour.
private func defaultStart() -> Date {
    let cal = Calendar.current
    let tomorrow = cal.date(byAdding: .day, value: 1, to: .now) ?? .now
    return cal.date(bySettingHour: cal.component(.hour, from: tomorrow), minute: 0, second: 0, of: tomorrow) ?? tomorrow
}

/// Coach: add an event to a group, with start and end time, what it includes, a timeline and what to bring.
/// Members are told about it, can open it for the full details, and can tap Going.
struct CreateEventView: View {
    @Environment(GroupStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let groupID: UUID

    private let editingEvent: GroupEvent?

    init(groupID: UUID, event: GroupEvent? = nil) {
        self.groupID = groupID
        self.editingEvent = event
        if let event {
            _title = State(initialValue: event.title)
            let location = event.place.components(separatedBy: " · ")
            _place = State(initialValue: location.first ?? "")
            _locationInfo = State(initialValue: location.dropFirst().joined(separator: " · "))
            _details = State(initialValue: event.details)
            _activities = State(initialValue: Set(event.activities))
            let items = event.whatToBring.components(separatedBy: ",").map { $0.trimmed }
            _bring = State(initialValue: Set(items.filter { Self.bringOptions.contains($0) }))
            _whatToBring = State(initialValue: items.filter { !Self.bringOptions.contains($0) }.joined(separator: ", "))
            _date = State(initialValue: event.date)
            _endDate = State(initialValue: event.endsAt)
            _segments = State(initialValue: event.schedule)
            _segStart = State(initialValue: event.date)
            _segEnd = State(initialValue: min(event.date.addingTimeInterval(1800), event.endsAt))
        }
    }

    @State private var title = ""
    @State private var place = ""
    @State private var details = ""
    @State private var activities: Set<EventActivity> = []
    @State private var whatToBring = ""
    @State private var locationInfo = ""
    @State private var bring: Set<String> = []
    private static let bringOptions = ["Water bottle", "Towel", "Running shoes", "Yoga mat", "Gloves", "Sunscreen"]
    @State private var date = defaultStart()
    @State private var endDate = defaultStart().addingTimeInterval(3600)
    @State private var errorMessage: String?

    // The timeline builder
    @State private var segments: [EventSegment] = []
    @State private var segActivity: EventActivity = .warmUp
    @State private var segStart = defaultStart()
    @State private var segEnd = defaultStart().addingTimeInterval(1800)
    @State private var segNote = ""
    @State private var scheduleError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VYBETextField(label: "Event title", placeholder: "For example Sunrise 5K", text: $title)
                VYBETextField(label: "Place", placeholder: "For example Riverside Park", text: $place)
                VYBETextField(label: "Location details", placeholder: "Address, landmark or map link", text: $locationInfo)

                VStack(alignment: .leading, spacing: 8) {
                    DatePicker("Starts", selection: $date)
                    DatePicker("Ends", selection: $endDate, in: date...)
                }
                .font(.vybe(14, .medium))
                .foregroundStyle(VYBEColor.text)
                .tint(VYBEColor.green)

                VYBETextArea(label: "About this event", placeholder: "What will you do together?",
                             text: $details, limit: 300)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Activities included")
                        .font(.vybe(14, .medium))
                        .foregroundStyle(VYBEColor.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(EventActivity.allCases) { item in
                                FilterChip(title: item.rawValue, isSelected: activities.contains(item)) {
                                    if activities.contains(item) { activities.remove(item) } else { activities.insert(item) }
                                }
                            }
                        }
                    }
                }

                scheduleSection

                ForEach(Self.bringOptions, id: \.self) { item in
                    Toggle(item, isOn: Binding(get: { bring.contains(item) }, set: { value in
                        if value { bring.insert(item) } else { bring.remove(item) }
                    }))
                }
                VYBETextField(label: "Other items to bring", placeholder: "For example water bottle, towel",
                              text: $whatToBring)

                FieldError(message: errorMessage)
                PrimaryButton(title: editingEvent == nil ? "Create Event" : "Save Changes") { create() }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .navigationTitle(editingEvent == nil ? "New Event" : "Edit Event")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .onChange(of: date) { oldValue, newValue in
            if editingEvent != nil {
                let shift = newValue.timeIntervalSince(oldValue)
                endDate = endDate.addingTimeInterval(shift)
                for i in segments.indices {
                    segments[i].start = segments[i].start.addingTimeInterval(shift)
                    segments[i].end = segments[i].end.addingTimeInterval(shift)
                }
            }
            if endDate <= newValue { endDate = newValue.addingTimeInterval(3600) }
            if segments.isEmpty {
                segStart = newValue
                segEnd = newValue.addingTimeInterval(1800)
            }
        }
    }

    // MARK: - Timeline

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Schedule (optional)")
                .font(.vybe(14, .medium))
                .foregroundStyle(VYBEColor.text)
            Text("Split the event into parts, for example 2:00 to 3:00 warm-up, then 3:00 to 4:00 cardio.")
                .font(.vybe(12))
                .foregroundStyle(VYBEColor.subtext)

            ForEach(segments) { part in
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(part.start.formatted(date: .omitted, time: .shortened)) to \(part.end.formatted(date: .omitted, time: .shortened)) · \(part.activity.rawValue)")
                            .font(.vybe(13, .semibold))
                            .foregroundStyle(VYBEColor.text)
                        if !part.note.isEmpty {
                            Text(part.note)
                                .font(.vybe(12))
                                .foregroundStyle(VYBEColor.subtext)
                        }
                    }
                    Spacer(minLength: 0)
                    Button {
                        segments.removeAll { $0.id == part.id }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14))
                            .foregroundStyle(VYBEColor.error)
                    }
                }
                .vybeCard()
            }

            VStack(alignment: .leading, spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(EventActivity.allCases) { item in
                            FilterChip(title: item.rawValue, isSelected: segActivity == item) { segActivity = item }
                        }
                    }
                }
                DatePicker("From", selection: $segStart, displayedComponents: .hourAndMinute)
                DatePicker("To", selection: $segEnd, displayedComponents: .hourAndMinute)
                VYBETextField(label: "What will you do? (optional)", placeholder: "For example easy jog and stretches",
                              text: $segNote)
                FieldError(message: scheduleError)
                OutlineButton(title: "Add to schedule") { addSegment() }
            }
            .font(.vybe(14, .medium))
            .foregroundStyle(VYBEColor.text)
            .tint(VYBEColor.green)
            .vybeCard()
        }
    }

    /// The pickers only choose a time of day, so put it on the event's start day.
    private func onEventDay(_ time: Date) -> Date {
        let cal = Calendar.current
        let parts = cal.dateComponents([.hour, .minute], from: time)
        return cal.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: date) ?? time
    }

    private func addSegment() {
        let start = onEventDay(segStart)
        let end = onEventDay(segEnd)
        guard end > start else {
            scheduleError = "The end time must be after the start time."
            return
        }
        guard start >= date, end <= endDate else {
            scheduleError = "Each part must fit inside the event time."
            return
        }
        segments.append(EventSegment(activity: segActivity, start: start, end: end, note: segNote.trimmed))
        segments.sort { $0.start < $1.start }
        scheduleError = nil
        segNote = ""
        // The next part starts where this one ended.
        segStart = end
        segEnd = min(end.addingTimeInterval(1800), endDate)
    }

    // MARK: - Create

    private func create() {
        guard let group = store.group(withID: groupID) else { return }
        // Keep the activities in the same order as the chips.
        let chosen = EventActivity.allCases.filter { activities.contains($0) }
        do {
            if let event = editingEvent {
                try store.editEvent(event, in: group, title: title, place: [place, locationInfo].filter { !$0.trimmed.isEmpty }.joined(separator: " · "), date: date, endDate: endDate, details: details, activities: chosen, whatToBring: (bring.sorted() + [whatToBring]).filter { !$0.trimmed.isEmpty }.joined(separator: ", "), schedule: segments)
            } else {
            try store.addEvent(to: group, title: title, place: [place, locationInfo].filter { !$0.trimmed.isEmpty }.joined(separator: " · "), date: date, endDate: endDate,
                               details: details, activities: chosen, whatToBring: (bring.sorted() + [whatToBring]).filter { !$0.trimmed.isEmpty }.joined(separator: ", "),
                               schedule: segments)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/*
#Preview {
    let store = GroupStore()
    NavigationStack { CreateEventView(groupID: store.groups[0].id) }
        .environment(store)
}
*/
