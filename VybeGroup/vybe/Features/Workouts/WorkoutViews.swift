import SwiftUI
import Combine

// MARK: - Workout screens

struct WorkoutDashboardView: View {
    @ObservedObject var store: WorkoutStore
    @State private var selected = WorkoutType.cardio
    @State private var goal = 30
    @State private var selectedActivities: Set<String> = []
    @State private var showingSession = false
    @State private var showingBadges = false

    private var activityOptions: [String] {
        switch selected {
        case .strength:
            return VYBECatalog.exercises
        case .cardio:
            return ["Treadmill", "Elliptical", "Rowing", "Stair Climber", "Jump Rope"]
        case .yoga:
            return ["Sun Salutation", "Stretching", "Mobility", "Balance", "Breathing"]
        case .walking:
            return ["Outdoor Walk", "Indoor Walk", "Brisk Walk"]
        case .cycling:
            return ["Outdoor Cycling", "Stationary Bike", "Spin Class"]
        case .hiit:
            return ["Burpees", "Jump Squats", "Mountain Climbers", "High Knees", "Rest Intervals"]
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Choose your workout type")
                        .font(.headline)
                        .foregroundStyle(Theme.text)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        typeCard(.strength, icon: "dumbbell.fill", text: "Weights & resistance")
                        typeCard(.cardio, icon: "figure.run", text: "Cardio & endurance")
                        typeCard(.hiit, icon: "heart.fill", text: "High-intensity intervals")
                        typeCard(.yoga, icon: "figure.yoga", text: "Stretch & balance")
                        typeCard(.walking, icon: "figure.walk", text: "Walking")
                        typeCard(.cycling, icon: "bicycle", text: "Cycling")
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Choose the activities")
                            .font(.headline)
                            .foregroundStyle(Theme.text)
                        Text("Select the specific exercises or activities you plan to do.")
                            .font(.caption)
                            .foregroundStyle(Theme.secondary)
                        ForEach(activityOptions, id: \.self) { activity in
                            Button {
                                if selectedActivities.contains(activity) {
                                    selectedActivities.remove(activity)
                                } else {
                                    selectedActivities.insert(activity)
                                }
                            } label: {
                                HStack {
                                    Text(activity)
                                        .foregroundStyle(Theme.text)
                                    Spacer()
                                    Image(systemName: selectedActivities.contains(activity) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(Theme.accent)
                                }
                                .padding(.vertical, 7)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .card()

                    Stepper("Session goal: \(goal) min", value: $goal, in: 5...180, step: 5)
                        .card()

                    NavigationLink("Workout History") { WorkoutHistoryView(store: store) }
                        .card()
                    Button("Achievements") { showingBadges = true }
                        .card()
                }
                .padding()
            }
            // Pinned above the tab bar so it is visible without scrolling.
            .safeAreaInset(edge: .bottom) {
                Button { showingSession = true } label: {
                    Label("Start \(selected.displayName) Workout", systemImage: "play.fill")
                }
                .buttonStyle(MainButtonStyle())
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Theme.background)
            }
            .navigationTitle("My Workouts")
            .vybeScreen()
            .onChange(of: selected) { _, _ in selectedActivities.removeAll() }
            .fullScreenCover(isPresented: $showingSession) {
                ActiveSessionView(store: store, type: selected, goal: goal,
                                  plannedActivities: activityOptions.filter { selectedActivities.contains($0) })
            }
            .sheet(isPresented: $showingBadges) { BadgeListView(store: store) }
        }
    }

    private func typeCard(_ type: WorkoutType, icon: String, text: String) -> some View {
        Button { selected = type } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                    Spacer(minLength: 4)
                    Image(systemName: selected == type ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(Theme.accent)
                }
                Text(type.displayName).font(.headline).foregroundStyle(Theme.text)
                Text(text).font(.caption).foregroundStyle(Theme.secondary)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 105, alignment: .leading)
            .padding(14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.accent, lineWidth: selected == type ? 2 : 1).opacity(selected == type ? 1 : 0.12))
        }
        .buttonStyle(.plain)
    }
}

struct ActiveSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: WorkoutStore
    let type: WorkoutType
    let goal: Int
    let plannedActivities: [String]

    @State private var startedAt = Date()
    @State private var hasStarted = false
    // For strength, the timer waits for the first set.
    @State private var timerStarted = false
    @State private var runningSince: Date? = nil
    @State private var savedSeconds = 0
    @State private var now = Date()
    @State private var logs: [ExerciseLog] = []
    @State private var reps = 10
    @State private var weight = 0
    @State private var notes = ""
    @State private var distance = ""
    @State private var finishedMinutes: Int?
    @State private var confirmDiscard = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var elapsed: Int {
        savedSeconds + (runningSince.map { max(0, Int(now.timeIntervalSince($0))) } ?? 0)
    }

    private var activities: [String] {
        switch type {
        case .strength: return VYBECatalog.exercises
        case .yoga: return ["Sun Salutation", "Stretching", "Mobility", "Balance", "Breathing"]
        case .walking: return ["Outdoor Walk", "Indoor Walk", "Brisk Walk"]
        case .cycling: return ["Outdoor Cycling", "Stationary Bike", "Spin Class"]
        case .hiit: return ["Burpees", "Jump Squats", "Mountain Climbers", "High Knees"]
        case .cardio: return ["Treadmill", "Elliptical", "Rowing", "Stair Climber", "Jump Rope"]
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let minutes = finishedMinutes {
                        summary(minutes)
                    } else {
                        session
                    }
                }
                .padding()
            }
            .navigationTitle("\(type.displayName) Session")
            .navigationBarTitleDisplayMode(.inline)
            .vybeScreen()
            .onAppear {
                // Start once. onAppear can run again, so don't reset the session.
                guard !hasStarted else { return }
                logs = plannedActivities.map { ExerciseLog(name: $0, sets: []) }
                hasStarted = true
                if type != .strength { startTimer() }
            }
            .onReceive(ticker) { now = $0 }
        }
    }

    @ViewBuilder private var session: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ELAPSED TIME").font(.caption)
            HStack {
                Text(String(format: "%02d:%02d", elapsed / 60, elapsed % 60))
                    .font(.largeTitle.bold()).monospacedDigit()
                Spacer()
                if timerStarted {
                    Button(runningSince == nil ? "Resume" : "Pause") { toggleTimer() }
                        .buttonStyle(.bordered)
                }
            }
            if !timerStarted {
                Text("The timer starts when you add your first set.").font(.caption)
            }
            ProgressView(value: Double(min(elapsed, goal * 60)), total: Double(goal * 60))
            Text("Session goal: \(goal) min").font(.caption)
        }
        .card()

        VStack(alignment: .leading, spacing: 10) {
            if type == .strength {
                Stepper("Reps: \(reps)", value: $reps, in: 1...50)
                Stepper("Weight: \(weight) kg", value: $weight, in: 0...300)
            }
            Menu {
                ForEach(activities, id: \.self) { name in
                    Button(name) { add(name) }
                }
            } label: {
                Label(type == .strength ? "Add Set" : "Add Activity", systemImage: "plus")
            }
            if logs.isEmpty { Text("No activities added yet").font(.caption) }
            ForEach(logs) { log in
                HStack {
                    Text(type == .strength ? "\(log.name): \(log.sets.count) sets" : log.name)
                    Spacer()
                    Button(role: .destructive) {
                        logs.removeAll { $0.id == log.id }
                    } label: { Image(systemName: "trash") }
                }
            }
        }
        .card()

        if type == .cardio {
            TextField("Distance in km (optional)", text: $distance)
                .keyboardType(.decimalPad)
                .card()
        }

        TextField("Session notes (optional)", text: $notes, axis: .vertical)
            .card()

        Button("Finish Workout") { finish() }
            .buttonStyle(MainButtonStyle())
            .disabled(type == .strength && logs.allSatisfy { $0.sets.isEmpty })
        if type == .strength && logs.allSatisfy({ $0.sets.isEmpty }) {
            Text("Add at least one set to finish.").font(.caption)
        }

        Button("Discard Workout", role: .destructive) { confirmDiscard = true }
            .confirmationDialog("Discard this workout?", isPresented: $confirmDiscard) {
                Button("Discard", role: .destructive) { dismiss() }
            }
    }

    @ViewBuilder private func summary(_ minutes: Int) -> some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 60)).foregroundStyle(Theme.accent)
        Text("Workout Completed!").font(.title2.bold()).foregroundStyle(Theme.text)
        VStack(spacing: 10) {
            LabeledContent("Duration", value: "\(minutes) min")
            LabeledContent("Activities logged", value: "\(logs.count)")
            LabeledContent("Sets recorded", value: "\(logs.reduce(0) { $0 + $1.sets.count })")
        }
        .card()
        Button("Back to Home") { dismiss() }
            .buttonStyle(MainButtonStyle())
    }

    private func toggleTimer() {
        now = Date()
        if runningSince == nil {
            runningSince = now
        } else {
            savedSeconds = elapsed
            runningSince = nil
        }
    }

    private func startTimer() {
        startedAt = Date()
        now = startedAt
        runningSince = startedAt
        timerStarted = true
    }

    private func add(_ name: String) {
        if !timerStarted { startTimer() }
        let sets = type == .strength ? [ExerciseSet(reps: reps, weightKg: Double(weight))] : []
        if let index = logs.firstIndex(where: { $0.name == name }) {
            logs[index].sets.append(contentsOf: sets)
        } else {
            logs.append(ExerciseLog(name: name, sets: sets))
        }
    }

    private func finish() {
        guard hasStarted else { return }
        now = Date()
        let minutes = max(1, elapsed / 60)
        let fullNotes = distance.isEmpty ? notes : "Distance: \(distance) km\n\(notes)"
        store.saveWorkout(type: type, source: "manual", startedAt: startedAt,
                          durationMin: minutes, exercises: logs, notes: fullNotes)
        finishedMinutes = minutes
    }
}

struct WorkoutHistoryView: View {
    @ObservedObject var store: WorkoutStore

    var body: some View {
        List {
            if store.workouts.isEmpty { Text("No workouts yet") }
            ForEach(store.workouts) { workout in
                NavigationLink {
                    WorkoutDetailView(workout: workout, store: store)
                } label: {
                    VStack(alignment: .leading) {
                        Text(workout.type.displayName).font(.headline)
                        Text("\(workout.startedAt.formatted(date: .abbreviated, time: .shortened)) • \(workout.durationMin) min")
                            .font(.caption)
                    }
                }
            }
            .onDelete { offsets in
                let ids = offsets.map { store.workouts[$0].id }
                ids.forEach { store.deleteWorkout(id: $0) }
            }
        }
        .navigationTitle("Workout History")
        .vybeScreen()
    }
}

struct WorkoutDetailView: View {
    let workout: WorkoutSession
    @ObservedObject var store: WorkoutStore

    var body: some View {
        List {
            LabeledContent("Type", value: workout.type.displayName)
            LabeledContent("Date", value: workout.startedAt.formatted(date: .long, time: .shortened))
            LabeledContent("Duration", value: "\(workout.durationMin) min")
            LabeledContent("Estimated Calories", value: "\(workout.caloriesEst)")
            LabeledContent("Source", value: workout.source)
            if !workout.notes.isEmpty { Text(workout.notes) }
            ForEach(workout.exercises) { exercise in
                Section(exercise.name) {
                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                        Text("Set \(index + 1): \(set.reps) reps • \(set.weightKg, specifier: "%.1f") kg")
                    }
                }
            }
        }
        .navigationTitle("Workout Details")
            .vybeScreen()
    }
}

struct BadgeListView: View {
    @ObservedObject var store: WorkoutStore

    var body: some View {
        NavigationStack {
            List {
                ForEach(VYBECatalog.badges) { badge in
                    BadgeRow(
                        badge: badge,
                        earned: store.earnedBadges.first(where: { $0.id == badge.id }),
                        progress: store.progress(for: badge.id)
                    )
                }
            }
            .navigationTitle("Achievements")
            .vybeScreen()
        }
    }
}

struct BadgeRow: View {
    let badge: BadgeDefinition
    let earned: EarnedBadge?
    let progress: Int

    // An earned badge always shows as complete.
    private var done: Int {
        earned == nil ? min(progress, badge.target) : badge.target
    }

    private var statusText: String {
        guard let earned else { return "Not earned yet" }
        return "Earned: " + earned.earnedAt.formatted(date: .abbreviated, time: .omitted)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(badge.displayName).font(.headline)
                Spacer()
                Image(systemName: earned == nil ? "lock" : "checkmark.seal.fill")
                    .foregroundStyle(earned == nil ? Color.gray : Color.orange)
            }
            Text(badge.requirement).font(.caption)

            if badge.id == "challengeStar" {
                Text("Needs the challenges feature").font(.caption)
            } else {
                ProgressView(value: Double(done), total: Double(badge.target))
                Text("\(done) of \(badge.target)").font(.caption)
            }
            Text(statusText).font(.caption)
        }
        .padding(.vertical, 4)
    }
}
