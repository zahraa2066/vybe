import SwiftUI
import Combine
import MapKit
import CoreLocation

// MARK: - Run screens

struct RunRecordingView: View {
    @StateObject private var recorder = RunRecorder()
    @ObservedObject var workoutStore: WorkoutStore
    @State private var savedRuns: [RunSession] = []
    @State private var showingSummary = false
    @State private var currentSummary: RunSession?
    @State private var raceRun: RunSession?
    @State private var camera: MapCameraPosition = .userLocation(fallback: .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 26.07, longitude: 50.55),
        span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5))))
    @State private var showFinishConfirmation = false
    @State private var errorMessage: String?

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let savedRunsKey = "vybe.runs.v1"

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                routeMap
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)

                if let raceRun {
                    HStack {
                        Text(raceText(raceRun)).font(.subheadline.bold())
                        if !recorder.isRecording {
                            Button("Cancel Race") { self.raceRun = nil }
                        }
                    }
                }

                HStack(spacing: 20) {
                    metric("Time", value: formattedTime(recorder.elapsedSec))
                    metric("Distance", value: String(format: "%.2f km", recorder.distanceM / 1000))
                    metric("Pace /km", value: currentPace)
                }

                if recorder.locationPermissionDenied {
                    Text("Location access is denied. Enable Location While Using the App in Settings.")
                        .font(.caption).foregroundStyle(.red).padding(.horizontal)
                }
                if recorder.gpsLost {
                    Label("GPS signal is weak or unavailable", systemImage: "location.slash")
                        .foregroundStyle(.orange)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.caption)
                }

                HStack {
                    if !recorder.isRecording {
                        Button(raceRun == nil ? "Start Run" : "Start Race") {
                            errorMessage = nil
                            recorder.start()
                        }
                            .buttonStyle(.borderedProminent)
                    } else {
                        Button(recorder.isPaused ? "Resume" : "Pause") {
                            recorder.isPaused ? recorder.resume() : recorder.pause()
                        }
                        .buttonStyle(.bordered)

                        Button("Finish") { showFinishConfirmation = true }
                            .buttonStyle(.borderedProminent)

                        // Lets the user stop a run that is too short to save.
                        Button("Discard", role: .destructive) {
                            errorMessage = nil
                            recorder.discard()
                        }
                    }
                }

                if !savedRuns.isEmpty {
                    List {
                        Section("Run History") {
                            ForEach(savedRuns) { run in
                                NavigationLink {
                                    RunDetailView(run: run) { raceRun = run }
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(run.name).font(.headline)
                                        Text("\(String(format: "%.2f", run.distanceM / 1000)) km • \(formattedTime(run.durationSec)) • \(run.averagePaceText)")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .disabled(recorder.isRecording)
                            }
                        }
                    }
                } else {
                    Text("No saved runs yet.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.top)
            .navigationTitle("Run Tracking")
            .vybeScreen()
            .onChange(of: recorder.isRecording) { _, recording in
                // Keep the screen on so GPS keeps recording.
                UIApplication.shared.isIdleTimerDisabled = recording
            }
            .onAppear {
                loadSavedRuns()
                recorder.requestPermission()
            }
            .onReceive(ticker) { _ in recorder.updateElapsedTime() }
            .confirmationDialog("Do you want to finish this run?", isPresented: $showFinishConfirmation) {
                Button("Finish and Save Summary", role: .destructive) { finishRun() }
                Button("Continue Running", role: .cancel) { }
            }
            .sheet(isPresented: $showingSummary) {
                if let run = currentSummary {
                    RunSummaryView(run: run) { name, privacy in
                        var saved = run
                        if let old = raceRun {
                            let gap = raceGap(old, distance: run.distanceM, seconds: run.durationSec)
                            saved.raceResults.append(RunRaceResult(result: gap >= 0 ? "Ahead" : "Behind", differenceSec: abs(gap), createdAt: Date()))
                            raceRun = nil
                        }
                        saved.name = name
                        saved.visibility = privacy
                        savedRuns.insert(saved, at: 0)
                        FirebaseSync.upload(saved, id: saved.id, folder: "runs")
                        persistSavedRuns()

                        // Also add this run to the cardio workout history.
                        workoutStore.saveWorkout(
                            type: .cardio,
                            source: "run",
                            startedAt: saved.startedAt,
                            durationMin: max(1, saved.durationSec / 60),
                            notes: "Outdoor run: \(Int(saved.distanceM)) meters"
                        )
                    }
                }
            }
        }
    }

    private var routeMap: some View {
        Map(position: $camera) {
            UserAnnotation()
            if recorder.route.count > 1 {
                MapPolyline(coordinates: recorder.route.map(\.coordinate))
                    .stroke(.blue, lineWidth: 5)
            }
            if let first = recorder.route.first {
                Annotation("Start", coordinate: first.coordinate) {
                    Image(systemName: "flag.fill").foregroundStyle(.green)
                }
            }
            if let last = recorder.route.last {
                Annotation("Your Location", coordinate: last.coordinate) {
                    Image(systemName: "figure.run").foregroundStyle(.blue)
                }
            }
        }
        .mapControlVisibility(.visible)
    }

    // Positive means faster than the old run's average pace.
    private func raceGap(_ old: RunSession, distance: Double, seconds: Int) -> Int {
        guard old.distanceM > 0 else { return 0 }
        return Int(distance / old.distanceM * Double(old.durationSec)) - seconds
    }

    private func raceText(_ old: RunSession) -> String {
        guard recorder.isRecording, recorder.distanceM > 0 else { return "Racing: \(old.name)" }
        let gap = raceGap(old, distance: recorder.distanceM, seconds: recorder.elapsedSec)
        return "\(abs(gap)) sec \(gap >= 0 ? "ahead" : "behind")"
    }

    private var currentPace: String {
        guard recorder.distanceM > 0 else { return "--" }
        let seconds = Double(recorder.elapsedSec) / (recorder.distanceM / 1000)
        return String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack {
            Text(value).font(.title3.bold()).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity)
    }

    private func formattedTime(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func loadSavedRuns() {
        guard let data = UserDefaults.standard.data(forKey: savedRunsKey),
              let runs = try? JSONDecoder().decode([RunSession].self, from: data) else { return }
        savedRuns = runs
    }

    private func persistSavedRuns() {
        guard let data = try? JSONEncoder().encode(savedRuns) else { return }
        UserDefaults.standard.set(data, forKey: savedRunsKey)
    }

    private func finishRun() {
        guard let run = recorder.finish() else {
            errorMessage = "The run cannot be saved. The minimum distance is 100 meters and the minimum duration is 1 minute."
            return
        }
        currentSummary = run
        showingSummary = true
    }
}

struct RunSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    let run: RunSession
    let onSave: (String, String) -> Void
    @State private var name: String
    @State private var visibility = "private"

    init(run: RunSession, onSave: @escaping (String, String) -> Void) {
        self.run = run
        self.onSave = onSave
        _name = State(initialValue: run.name)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Run Summary") {
                    LabeledContent("Distance", value: String(format: "%.2f km", run.distanceM / 1000))
                    LabeledContent("Time", value: "\(run.durationSec / 60) min")
                    LabeledContent("Pace", value: run.averagePaceText)
                }
                Section("Save and Privacy") {
                    TextField("Run Name", text: $name)
                    Picker("Who can see this route?", selection: $visibility) {
                        Text("Private").tag("private")
                        Text("Friends").tag("friends")
                    }
                    Text("Route sharing is not available yet. Runs stay on this device.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button("Save Run") {
                    onSave(name.isEmpty ? "My Run" : name, visibility)
                    dismiss()
                }
                Button("Discard", role: .destructive) { dismiss() }
            }
            .navigationTitle("Run Summary")
            .vybeScreen()
            .interactiveDismissDisabled()
        }
    }
}

struct RunDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let run: RunSession
    let onRace: () -> Void

    var body: some View {
        List {
            Map {
                MapPolyline(coordinates: run.route.map(\.coordinate))
                    .stroke(Theme.accent, lineWidth: 5)
            }
            .frame(height: 250)
            LabeledContent("Distance", value: String(format: "%.2f km", run.distanceM / 1000))
            LabeledContent("Time", value: String(format: "%d:%02d", run.durationSec / 60, run.durationSec % 60))
            LabeledContent("Average Pace", value: run.averagePaceText)
            ForEach(run.raceResults) { race in
                LabeledContent("Race", value: "\(race.differenceSec) sec \(race.result.lowercased())")
            }
            Button("Race This Run") {
                onRace()
                dismiss()
            }
        }
        .navigationTitle(run.name)
        .vybeScreen()
    }
}
