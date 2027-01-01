// VYBE Features 9 and 10. Needs iOS 17 and the Info.plist key 'Privacy - Camera Usage Description'.
import AVFoundation
import AudioToolbox
import Charts
import PhotosUI
import SwiftUI
import Combine
import UIKit
import UniformTypeIdentifiers
import Vision

// MARK: - Core

let green = Color(red: 0.18, green: 0.29, blue: 0.22)
let cream = Color(red: 0.96, green: 0.95, blue: 0.92)

struct Comment: Codable, Identifiable { var id = UUID(); var author, text: String }
struct Post: Codable, Identifiable {
    var id = UUID(); var author, text, audience: String; var image: Data?
    var likes: [String] = [], comments: [Comment] = [], verified = false, removed = false, date = Date()
}
struct Friendship: Codable, Identifiable { var id = UUID(); var from, to: String; var accepted = false }
struct Proof: Codable, Identifiable {
    var id = UUID(); var user: String; var day: Date; var steps: Int; var caption: String; var image: Data
    var status = "Pending", reason = "", sent = Date(); var decided: Date?
}
struct Challenge: Codable, Identifiable {
    var id = UUID(); var name, about, creator, scope: String; var start, end: Date; var goal: Int; var image: Data?
    var invited: [String] = [], members: [String] = [], proofs: [Proof] = [], cancelled = false
    var ended: Bool { Date() >= Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: end))! }
}
struct PoseSession: Codable, Identifiable {
    var id = UUID(); var user, exercise: String; var reps: Int; var errors: [String: Int]
    var score, seconds: Int; var edited = false, shared = false, date = Date()
}
struct DB: Codable {
    var posts: [Post] = [], friends: [Friendship] = [], challenges: [Challenge] = [], sessions: [PoseSession] = []
    var notes: [String: [String]] = [:], reports: [String] = [], badges: [String] = []
}

/// Local stand-ins for teammates' shared pieces (login, notifications, reports, workouts, badges, groups).
/// Replace these with their real functions when the project is merged.
final class Store: ObservableObject {
    static let users = ["fate", "sam", "mia", "coach", "admin"]
    let group = "Move Together"
    let url = URL.documentsDirectory.appending(path: "vybe.json")
    @Published var me = "fate"
    @Published var suspended = false
    @Published var d = DB() { didSet { try? JSONEncoder().encode(d).write(to: url) } }
    init() { if let x = try? Data(contentsOf: url), let v = try? JSONDecoder().decode(DB.self, from: x) { d = v } }
    func createNotification(_ user: String, _ text: String) { d.notes[user, default: []].insert(text, at: 0) }
    func report(_ what: String) { if !d.reports.contains(me + what) { d.reports.append(me + what) } }
    func saveWorkout(_ s: PoseSession) { print("TODO Feature 3 saveWorkout:", s.exercise, s.reps) }
    func awardBadge(_ user: String) { if !d.badges.contains(user) { d.badges.append(user); createNotification(user, "Badge earned: Challenge Star") } }
    var friendNames: [String] { d.friends.filter { $0.accepted && ($0.from == me || $0.to == me) }.map { $0.from == me ? $0.to : $0.from } }
}

struct ImagePick: View {
    @Binding var data: Data?
    @State var item: PhotosPickerItem?
    @State var error = ""
    var body: some View {
        PhotosPicker(data == nil ? "Choose image" : "Replace image", selection: $item, matching: .images)
        if let data, let img = UIImage(data: data) { Image(uiImage: img).resizable().scaledToFit().frame(maxHeight: 160) }
        Text(error.isEmpty ? "JPG or PNG, up to 10 MB" : error).font(.caption)
            .onChange(of: item) { _, new in
                Task { @MainActor in
                    guard let raw = try? await new?.loadTransferable(type: Data.self) else { return }
                    let ok = new?.supportedContentTypes.contains { $0.conforms(to: .jpeg) || $0.conforms(to: .png) } ?? false
                    guard ok, raw.count <= 10_000_000, let img = UIImage(data: raw) else { error = "Only JPG/PNG up to 10 MB"; return }
                    let scale = min(1, 800 / max(img.size.width, img.size.height))
                    let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
                    data = UIGraphicsImageRenderer(size: size).jpegData(withCompressionQuality: 0.6) { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
                    error = ""
                }
            }
    }
}

// MARK: - Social

struct Feed: View {
    @EnvironmentObject var db: Store
    @State var text = ""
    @State var audience = "Friends"
    @State var image: Data?
    var visible: [Post] {
        db.d.posts.filter { !$0.removed && ($0.author == db.me || $0.audience == db.group || db.friendNames.contains($0.author)) }
    }
    var body: some View {
        List {
            Section("Test controls (replaces Feature 1 login)") {
                Picker("Signed in as", selection: $db.me) { ForEach(Store.users, id: \.self) { Text($0) } }
                Toggle("Simulate suspended user", isOn: $db.suspended)
            }
            Section("Create post") {
                TextField("Share a small win", text: $text, axis: .vertical)
                Text("\(text.count)/500").font(.caption)
                Picker("Who can see", selection: $audience) { Text("Friends").tag("Friends"); Text(db.group).tag(db.group) }
                ImagePick(data: $image).id(image == nil)
                Button("Publish") {
                    db.d.posts.insert(Post(author: db.me, text: text, audience: audience, image: image), at: 0)
                    text = ""; image = nil
                }.disabled(db.suspended || text.count > 500 || (text.trimmingCharacters(in: .whitespaces).isEmpty && image == nil))
            }
            if visible.isEmpty { Text("Your feed is empty. Add friends or join a group.") }
            ForEach(visible) { PostRow(post: $0) }
        }.navigationTitle("Community Feed").toolbar { NavigationLink { Inbox() } label: { Image(systemName: "bell") } }
    }
}

struct PostRow: View {
    @EnvironmentObject var db: Store
    let post: Post
    @State var comment = ""
    @State var edit = ""
    @State var open = false
    @State var editing = false
    @State var confirm = false
    func change(_ f: (inout Post) -> Void) {
        if let i = db.d.posts.firstIndex(where: { $0.id == post.id }) { f(&db.d.posts[i]) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(post.author).bold()
                if post.verified { Text("AI-verified").font(.caption).foregroundStyle(green) }
                Spacer()
                Menu {
                    if post.author == db.me {
                        Button("Edit text") { edit = post.text; editing = true }
                        Button("Delete", role: .destructive) { confirm = true }
                    } else { Button("Report") { db.report(post.id.uuidString) } }
                } label: { Image(systemName: "ellipsis") }
            }
            Text(post.text)
            if let data = post.image, let img = UIImage(data: data) { Image(uiImage: img).resizable().scaledToFit() }
            HStack {
                Button("\(post.likes.contains(db.me) ? "♥" : "♡") \(post.likes.count)") {
                    change { p in
                        if p.likes.contains(db.me) { p.likes.removeAll { $0 == db.me } }
                        else { p.likes.append(db.me); if p.author != db.me { db.createNotification(p.author, "\(db.me) liked your post") } }
                    }
                }
                Spacer()
                Button("\(post.comments.count) comments") { open.toggle() }
            }
            if open { comments }
        }.buttonStyle(.borderless)
        .alert("Edit post", isPresented: $editing) {
            TextField("Text", text: $edit)
            Button("Save") { if !edit.isEmpty || post.image != nil { change { $0.text = String(edit.prefix(500)) } } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this post?", isPresented: $confirm) { Button("Delete", role: .destructive) { change { $0.removed = true } } }
    }
    @ViewBuilder var comments: some View {
        ForEach(post.comments) { c in
            Text("\(c.author): \(c.text)").contextMenu {
                if c.author == db.me { Button("Delete comment", role: .destructive) { change { $0.comments.removeAll { $0.id == c.id } } } }
                else { Button("Report") { db.report(c.id.uuidString) } }
            }
        }
        HStack {
            TextField("Comment (max 200)", text: $comment)
            Button("Send") {
                change { $0.comments.append(Comment(author: db.me, text: String(comment.prefix(200)))) }
                if post.author != db.me { db.createNotification(post.author, "\(db.me) commented on your post") }
                comment = ""
            }.disabled(comment.isEmpty || db.suspended)
        }
    }
}

struct Inbox: View {
    @EnvironmentObject var db: Store
    var body: some View {
        List {
            ForEach(db.d.friends.filter { $0.to == db.me && !$0.accepted }) { f in
                HStack {
                    Text("\(f.from) wants to be friends"); Spacer()
                    Button("Accept") {
                        if let i = db.d.friends.firstIndex(where: { $0.id == f.id }) { db.d.friends[i].accepted = true }
                    }
                    Button("Decline", role: .destructive) { db.d.friends.removeAll { $0.id == f.id } }
                }.buttonStyle(.borderless)
            }
            ForEach(Array((db.d.notes[db.me] ?? []).enumerated()), id: \.offset) { Text($0.element) }
        }.navigationTitle("Notifications")
    }
}

struct Friends: View {
    @EnvironmentObject var db: Store
    @State var name = ""
    @State var message = ""
    @State var removing: String?
    var body: some View {
        List {
            TextField("Search username", text: $name).textInputAutocapitalization(.never)
            Button("Add Friend", action: add)
            Text(message)
            Section("Friends") {
                ForEach(db.friendNames, id: \.self) { f in
                    HStack { Text(f); Spacer(); Button("Remove") { removing = f } }.buttonStyle(.borderless)
                }
            }
        }.navigationTitle("Friends")
        .confirmationDialog("Remove friend?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("Remove", role: .destructive) {
                db.d.friends.removeAll { [$0.from, $0.to].contains(db.me) && [$0.from, $0.to].contains(removing ?? "") }
            }
        }
    }
    func add() {
        let n = name.lowercased()
        if !Store.users.contains(n) { message = "No member found." }
        else if n == db.me { message = "You cannot add yourself." }
        else if db.d.friends.contains(where: { [$0.from, $0.to].contains(db.me) && [$0.from, $0.to].contains(n) }) { message = "Already requested or friends." }
        else { db.d.friends.append(Friendship(from: db.me, to: n)); db.createNotification(n, "Friend request from \(db.me)"); message = "Request sent" }
    }
}

// MARK: - Challenges

let cal = Calendar.current

extension Store {
    /// Proofs not reviewed within 48 hours are approved. Also awards badges for ended challenges.
    func refreshChallenges() {
        var copy = d.challenges
        for i in copy.indices {
            for j in copy[i].proofs.indices where copy[i].proofs[j].status == "Pending" && Date().timeIntervalSince(copy[i].proofs[j].sent) > 172_800 {
                copy[i].proofs[j].status = "Approved"; copy[i].proofs[j].decided = Date()
            }
        }
        d.challenges = copy
        for c in copy where c.ended && !c.cancelled {
            let total = cal.dateComponents([.day], from: cal.startOfDay(for: c.start), to: cal.startOfDay(for: c.end)).day! + 1
            for m in c.members where days(c, m).count >= total { awardBadge(m) }
        }
    }
    func days(_ c: Challenge, _ user: String) -> [Proof] {
        c.proofs.filter { $0.user == user && $0.status == "Approved" && $0.steps >= c.goal }
    }
    /// Days completed, then total steps, then earlier approval.
    func ranking(_ c: Challenge) -> [(name: String, days: Int, steps: Int, last: Date)] {
        c.members.map { m in
            let all = c.proofs.filter { $0.user == m && $0.status == "Approved" }
            return (name: m, days: days(c, m).count, steps: all.reduce(0) { $0 + $1.steps }, last: all.compactMap(\.decided).max() ?? .distantFuture)
        }.sorted { a, b in
            if a.days != b.days { return a.days > b.days }
            if a.steps != b.steps { return a.steps > b.steps }
            return a.last < b.last
        }
    }
}

struct Challenges: View {
    @EnvironmentObject var db: Store
    var list: [Challenge] {
        db.d.challenges.filter { c in
            !c.cancelled && (c.scope != "friends" || c.creator == db.me || c.invited.contains(db.me) || c.members.contains(db.me))
        }
    }
    var body: some View {
        List {
            NavigationLink("Create challenge") { ChallengeForm() }
            if list.isEmpty { Text("No challenges yet") }
            ForEach(list) { c in NavigationLink("\(c.name) · \(c.scope)\(c.ended ? " · ended" : "")") { Detail(id: c.id) } }
        }.navigationTitle("Challenges").onAppear { db.refreshChallenges() }
    }
}

struct ChallengeForm: View {
    @EnvironmentObject var db: Store
    @Environment(\.dismiss) var dismiss
    var old: Challenge?
    @State var name = ""
    @State var about = ""
    @State var start = Date()
    @State var end = Date().addingTimeInterval(6 * 86400)
    @State var goal = 7000
    @State var image: Data?
    @State var invited: Set<String> = []
    var scope: String { db.me == "admin" ? "global" : db.me == "coach" ? "group" : "friends" }
    var body: some View {
        Form {
            TextField("Name", text: $name)
            TextField("Description", text: $about)
            DatePicker("Start", selection: $start, displayedComponents: .date)
            DatePicker("End", selection: $end, displayedComponents: .date)
            TextField("Daily step goal", value: $goal, format: .number).keyboardType(.numberPad)
            ImagePick(data: $image)
            if scope == "friends" {
                Section("Invite friends") {
                    ForEach(db.friendNames, id: \.self) { f in
                        Button("\(invited.contains(f) ? "✓ " : "")\(f)") { invited.formSymmetricDifference([f]) }
                    }
                }
            }
            Button("Save", action: save)
                .disabled(name.isEmpty || goal <= 0 || cal.startOfDay(for: end) <= cal.startOfDay(for: start) || db.suspended)
        }.navigationTitle("\(old == nil ? "New" : "Edit") \(scope) challenge")
        .onAppear {
            if let o = old, name.isEmpty { name = o.name; about = o.about; start = o.start; end = o.end; goal = o.goal; image = o.image; invited = Set(o.invited) }
        }
    }
    func save() {
        var c = old ?? Challenge(name: "", about: "", creator: db.me, scope: scope, start: start, end: end, goal: goal, members: [db.me])
        c.name = name; c.about = about; c.start = start; c.end = end; c.goal = goal; c.image = image; c.invited = Array(invited)
        if let i = db.d.challenges.firstIndex(where: { $0.id == c.id }) { db.d.challenges[i] = c } else { db.d.challenges.insert(c, at: 0) }
        invited.forEach { db.createNotification($0, "\(db.me) invited you to \(name)") }
        dismiss()
    }
}

struct Detail: View {
    @EnvironmentObject var db: Store
    let id: UUID
    @State var confirm = false
    var body: some View {
        if let i = db.d.challenges.firstIndex(where: { $0.id == id }) { content(db.d.challenges[i], i) }
    }
    func content(_ c: Challenge, _ i: Int) -> some View {
        List {
            if let data = c.image, let img = UIImage(data: data) { Image(uiImage: img).resizable().scaledToFit() }
            Text(c.about)
            Text("\(c.goal) steps daily · \(c.start.formatted(date: .abbreviated, time: .omitted)) to \(c.end.formatted(date: .abbreviated, time: .omitted))")
            Text("How it works: join, upload a step screenshot each day, the reviewer checks it. Approved days that reach the goal count.")
            if c.cancelled { Text("Cancelled") }
            else if c.ended { results(c) }
            else if !c.members.contains(db.me) { Button("Join Challenge") { db.d.challenges[i].members.append(db.me) } }
            else {
                NavigationLink("Upload daily proof") { Upload(id: id) }
                Button("Leave", role: .destructive) { db.d.challenges[i].members.removeAll { $0 == db.me } }
            }
            Section("Leaderboard") {
                ForEach(Array(db.ranking(c).enumerated()), id: \.offset) { n, r in Text("\(n + 1). \(r.name) · \(r.days) days · \(r.steps) steps") }
            }
            Section("Proofs") { ForEach(c.proofs) { p in ProofRow(id: id, proof: p) } }
            if c.creator == db.me && !c.ended && !c.cancelled {
                if Date() < cal.startOfDay(for: c.start) { NavigationLink("Edit") { ChallengeForm(old: c) } }
                Button("Cancel challenge", role: .destructive) { confirm = true }
            }
        }.navigationTitle(c.name)
        .confirmationDialog("Cancel this challenge?", isPresented: $confirm) {
            Button("Cancel challenge", role: .destructive) {
                db.d.challenges[i].cancelled = true
                c.members.forEach { db.createNotification($0, "\(c.name) was cancelled") }
            }
        }
    }
    @ViewBuilder func results(_ c: Challenge) -> some View {
        let rank = db.ranking(c)
        if let top = rank.first {
            let winners = rank.filter { $0.days == top.days && $0.steps == top.steps && $0.last == top.last }.map(\.name)
            Text("🏆 Winner: \(winners.joined(separator: ", "))").bold()
            if db.d.badges.contains(db.me) { Label("Challenge Star", systemImage: "star.fill") }
            if winners.contains(db.me) && !db.suspended {
                Button("Share result to feed") { db.d.posts.insert(Post(author: db.me, text: "I won \(c.name)!", audience: "Friends"), at: 0) }
            }
        }
    }
}

struct Upload: View {
    @EnvironmentObject var db: Store
    @Environment(\.dismiss) var dismiss
    let id: UUID
    @State var yesterday = false
    @State var steps = 0
    @State var caption = ""
    @State var image: Data?
    var day: Date { cal.date(byAdding: .day, value: yesterday ? -1 : 0, to: cal.startOfDay(for: Date()))! }
    var challenge: Challenge? { db.d.challenges.first { $0.id == id } }
    var mine: Proof? { challenge?.proofs.first { $0.user == db.me && $0.day == day } }
    var allowed: Bool {
        guard let c = challenge, !db.suspended, day >= cal.startOfDay(for: c.start), day <= c.end else { return false }
        if yesterday { return mine?.status == "Rejected" }
        return mine == nil || mine?.status != "Approved"
    }
    var body: some View {
        Form {
            Toggle("Re-upload yesterday's rejected proof", isOn: $yesterday)
            TextField("Step count", value: $steps, format: .number).keyboardType(.numberPad)
            TextField("Caption", text: $caption)
            ImagePick(data: $image)
            if let m = mine { Text("Current: \(m.status) \(m.reason)") }
            Button("Submit proof", action: submit).disabled(!allowed || steps <= 0 || image == nil)
        }.navigationTitle("Upload Proof")
    }
    func submit() {
        guard let i = db.d.challenges.firstIndex(where: { $0.id == id }), let image else { return }
        var p = Proof(user: db.me, day: day, steps: steps, caption: caption, image: image)
        let c = db.d.challenges[i]
        if c.scope == "global" { p.status = "Approved"; p.decided = Date() }
        else { db.createNotification(c.scope == "group" ? "coach" : c.creator, "New proof from \(db.me)") }
        db.d.challenges[i].proofs.removeAll { $0.user == db.me && $0.day == day }
        db.d.challenges[i].proofs.append(p)
        dismiss()
    }
}

struct ProofRow: View {
    @EnvironmentObject var db: Store
    let id: UUID
    let proof: Proof
    @State var reason = ""
    var challenge: Challenge? { db.d.challenges.first { $0.id == id } }
    var reviewer: Bool {
        guard let c = challenge, proof.user != db.me else { return false }
        return c.scope == "group" ? db.me == "coach" : c.scope == "friends" && c.creator == db.me
    }
    var body: some View {
        VStack(alignment: .leading) {
            Text("\(proof.user) · \(proof.steps) steps · \(proof.status)")
            Text("\(proof.day.formatted(date: .abbreviated, time: .omitted)) \(proof.caption) \(proof.reason)").font(.caption)
            if let img = UIImage(data: proof.image) { Image(uiImage: img).resizable().scaledToFit().frame(height: 120) }
            if reviewer && proof.status == "Pending" {
                TextField("Reason (needed to reject)", text: $reason)
                HStack {
                    Button("Approve") { decide("Approved") }
                    Spacer()
                    Button("Reject", role: .destructive) { decide("Rejected") }.disabled(reason.isEmpty)
                }
            } else if proof.user != db.me { Button("Report") { db.report(proof.id.uuidString) } }
            else if proof.status == "Pending" {
                Button("Delete proof", role: .destructive) { update { $0.proofs.removeAll { $0.id == proof.id } } }
            }
        }.buttonStyle(.borderless)
    }
    func update(_ f: (inout Challenge) -> Void) {
        if let i = db.d.challenges.firstIndex(where: { $0.id == id }) { f(&db.d.challenges[i]) }
    }
    func decide(_ status: String) {
        update { c in
            if let j = c.proofs.firstIndex(where: { $0.id == proof.id }) {
                c.proofs[j].status = status; c.proofs[j].decided = Date(); c.proofs[j].reason = status == "Rejected" ? reason : ""
            }
        }
        db.createNotification(proof.user, "Proof \(status.lowercased()) \(reason)")
    }
}

// MARK: - PoseCamera

typealias Joint = VNHumanBodyPoseObservation.JointName

final class PoseEngine: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    let queue = DispatchQueue(label: "pose")
    @Published var joints: [Joint: CGPoint] = [:]
    @Published var reps = 0
    @Published var message = "Place your phone about 2 m away so your whole body is visible."
    @Published var denied = false
    var errors: [String: Int] = [:]
    var clean = 0, shallow = 0, exercise = "Squat", started: Date?
    var seenSince: Date?, countFrom: Date?, lastAlert = Date.distantPast
    var down = false, lowest = 180.0, faults: Set<String> = []
    var score: Int { reps + shallow == 0 ? 0 : clean * 100 / (reps + shallow) }

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            self.queue.async {
                if ok, self.configure() { self.session.startRunning() } else { self.playSample(denied: !ok) }
            }
        }
    }
    func stop() { queue.async { self.session.stopRunning() } }
    func configure() -> Bool {
        if !session.inputs.isEmpty { return true }
        guard let cam = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: cam) else { return false }
        session.beginConfiguration()
        session.sessionPreset = .vga640x480
        session.addInput(input)
        let out = AVCaptureVideoDataOutput()
        out.setSampleBufferDelegate(self, queue: queue)
        session.addOutput(out)
        out.connection(with: .video)?.videoRotationAngle = 90
        out.connection(with: .video)?.isVideoMirrored = true
        session.commitConfiguration()
        return true
    }
    /// No camera (Simulator): reads sample.mov (upright, 3:4) if you add one to the VYBE folder.
    func playSample(denied: Bool) {
        DispatchQueue.main.async { self.denied = true; self.message = "Camera not allowed or not available." }
        guard let url = Bundle.main.url(forResource: "sample", withExtension: "mov") else { return }
        Task {
            let asset = AVURLAsset(url: url)
            guard let track = try? await asset.loadTracks(withMediaType: .video).first, let reader = try? AVAssetReader(asset: asset) else { return }
            let out = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            if #available(iOS 27.0, *) {
                do {
                    let provider = reader.outputProvider(for: out)
                    try reader.start()
                    while !Task.isCancelled, let sample = try await provider.next() {
                        queue.sync {
                            sample.withUnsafeSampleBuffer { buffer in
                                self.process(buffer)
                            }
                        }
                        try await Task.sleep(for: .milliseconds(33))
                    }
                } catch {
                    reader.cancelReading()
                }
            } else {
                await readLegacySample(reader: reader, output: out)
            }
        }
    }
    // Preserve sample playback on older iOS versions.
    @available(iOS, introduced: 17.0, deprecated: 27.0)
    private func readLegacySample(reader: AVAssetReader, output: AVAssetReaderTrackOutput) async {
        guard reader.canAdd(output) else { return }
        reader.add(output)
        guard reader.startReading() else { return }
        while !Task.isCancelled, let buffer = output.copyNextSampleBuffer() {
            queue.sync { process(buffer) }
            try? await Task.sleep(for: .milliseconds(33))
        }
    }
    func captureOutput(_ o: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from c: AVCaptureConnection) { process(buffer) }

    func process(_ buffer: CMSampleBuffer) {
        let request = VNDetectHumanBodyPoseRequest()
        try? VNImageRequestHandler(cmSampleBuffer: buffer, orientation: .up).perform([request])
        // Closest person = tallest skeleton
        let people = (request.results ?? []).compactMap { try? $0.recognizedPoints(.all) }.map { all in
            all.filter { $0.value.confidence > 0.3 }.mapValues { $0.location }
        }
        let height = { (p: [Joint: CGPoint]) -> CGFloat in (p.values.map(\.y).max() ?? 0) - (p.values.map(\.y).min() ?? 0) }
        let body = people.max { height($0) < height($1) } ?? [:]
        DispatchQueue.main.async { self.analyse(body) }
    }

    func analyse(_ p: [Joint: CGPoint]) {
        joints = p
        let left: [Joint] = [.leftShoulder, .leftElbow, .leftWrist, .leftHip, .leftKnee, .leftAnkle]
        let right: [Joint] = [.rightShoulder, .rightElbow, .rightWrist, .rightHip, .rightKnee, .rightAnkle]
        // Scale to 3:4 so angles are not distorted. Index: 0 shoulder, 1 elbow, 2 wrist, 3 hip, 4 knee, 5 ankle
        let sides = [left, right].map { $0.map { j in p[j].map { CGPoint(x: $0.x * 3, y: $0.y * 4) } } }
        let need = exercise == "Push-up" ? [0, 1, 2, 3, 5] : [0, 3, 4, 5]
        let full = sides.filter { s in need.allSatisfy { s[$0] != nil } }
        guard let s = full.first else {
            seenSince = nil; countFrom = nil; down = false
            message = p.isEmpty ? "Find better lighting" : "Step back so your whole body is visible"
            return
        }
        if seenSince == nil { seenSince = Date() }
        if countFrom == nil {
            guard Date().timeIntervalSince(seenSince!) >= 1 else { return }
            countFrom = Date().addingTimeInterval(3)
        }
        let wait = countFrom!.timeIntervalSinceNow
        if wait > 0 { message = "Starting in \(Int(wait) + 1)"; return }
        if started == nil { started = Date() }
        if message.hasPrefix("Starting") || message.hasPrefix("Step") || message.hasPrefix("Find") { message = "Go!" }

        func angle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
            let x = abs(atan2(a.y - b.y, a.x - b.x) - atan2(c.y - b.y, c.x - b.x)) * 180 / .pi
            return Double(x > 180 ? 360 - x : x)
        }
        var knee = 180.0, bent = s
        if exercise != "Push-up" {
            for side in full {
                let k = angle(side[3]!, side[4]!, side[5]!)
                if k <= knee { knee = k; bent = side }
            }
        }
        let value = exercise == "Push-up" ? angle(s[0]!, s[1]!, s[2]!) : knee
        if value < 140 { down = true }
        guard down else { return }
        lowest = min(lowest, value)
        if exercise == "Squat", Double(atan2(abs(s[0]!.x - s[3]!.x), s[0]!.y - s[3]!.y)) * 180 / .pi > 45 { fault("Keep your chest up") }
        if exercise == "Push-up", angle(s[0]!, s[3]!, s[5]!) < 160 { fault("Keep your hips in line") }
        if exercise == "Lunge", lowest < 120 {
            let shin = hypot(bent[4]!.x - bent[5]!.x, bent[4]!.y - bent[5]!.y)
            if abs(bent[4]!.x - bent[5]!.x) > shin * 0.4 { fault("Keep your front knee over your ankle") }
        }
        if value > 160 { finish() }
    }
    func fault(_ text: String) { faults.insert(text); alert(text) }
    func finish() {
        if lowest < (exercise == "Push-up" ? 90 : 100) {
            reps += 1
            if faults.isEmpty { clean += 1 }
        } else if exercise != "Lunge" && lowest > (exercise == "Squat" ? 110 : 90) { shallow += 1; faults.insert("Go lower"); alert("Go lower") }
        faults.forEach { errors[$0, default: 0] += 1 }
        faults = []; down = false; lowest = 180
    }
    func alert(_ text: String) {
        guard Date().timeIntervalSince(lastAlert) >= 3 else { return }
        lastAlert = Date(); message = text
        AudioServicesPlaySystemSound(1104)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

struct CameraView: UIViewRepresentable {
    let session: AVCaptureSession
    final class Preview: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self } }
    func makeUIView(context: Context) -> Preview {
        let v = Preview()
        let layer = v.layer as! AVCaptureVideoPreviewLayer
        layer.session = session; layer.videoGravity = .resizeAspectFill
        return v
    }
    func updateUIView(_ v: Preview, context: Context) {}
}

struct Skeleton: View {
    let joints: [Joint: CGPoint]
    var body: some View {
        Canvas { ctx, size in
            func at(_ j: Joint) -> CGPoint? { joints[j].map { CGPoint(x: $0.x * size.width, y: (1 - $0.y) * size.height) } }
            let bones: [[Joint]] = [[.leftWrist, .leftElbow, .leftShoulder, .rightShoulder, .rightElbow, .rightWrist],
                [.leftShoulder, .leftHip, .leftKnee, .leftAnkle], [.rightShoulder, .rightHip, .rightKnee, .rightAnkle], [.leftHip, .rightHip]]
            for bone in bones {
                for (a, b) in zip(bone, bone.dropFirst()) {
                    if let p = at(a), let q = at(b) { ctx.stroke(Path { $0.move(to: p); $0.addLine(to: q) }, with: .color(.yellow), lineWidth: 4) }
                }
            }
        }
    }
}

// MARK: - PoseViews

let exercises = ["Squat", "Push-up", "Lunge"]

struct PoseHome: View {
    var body: some View {
        List {
            ForEach(exercises, id: \.self) { e in NavigationLink("Start \(e)") { Workout(exercise: e) } }
            NavigationLink("Form Progress") { Progress() }
            NavigationLink("Session history") { History() }
        }.navigationTitle("AI Workout")
    }
}

struct Workout: View {
    @EnvironmentObject var db: Store
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var phase
    @Environment(\.openURL) var openURL
    let exercise: String
    @StateObject var pose = PoseEngine()
    @State var summary: PoseSession?
    @State var share = false
    @State var short = false
    @State var original = 0
    var body: some View {
        Group { if summary == nil { live } else { review } }
            .navigationTitle(exercise)
            .onAppear { pose.exercise = exercise; pose.start() }
            .onDisappear { pose.stop() }
            .onChange(of: phase) { _, p in if p == .background && summary == nil && pose.reps > 0 { save(make()); dismiss() } }
    }
    var live: some View {
        VStack {
            ZStack { CameraView(session: pose.session); Skeleton(joints: pose.joints) }.aspectRatio(0.75, contentMode: .fit)
            Text("\(pose.reps)").font(.system(size: 60, weight: .bold))
            Text(pose.message).multilineTextAlignment(.center)
            if pose.denied { Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) } }
            Button("End Session") { pose.stop(); original = pose.reps; summary = make() }.buttonStyle(.borderedProminent)
        }.padding()
    }
    var review: some View {
        Form {
            if let s = summary {
                Stepper("Reps: \(s.reps)", value: Binding(get: { summary?.reps ?? 0 }, set: { summary?.reps = $0 }), in: 0...500)
                Text("Form score: \(s.score)% · \(s.seconds) s")
                ForEach(s.errors.sorted { $0.key < $1.key }, id: \.key) { Text("\($0.key): \($0.value)") }
                Toggle("Share to feed", isOn: $share)
                Button("Save") { if s.reps < 3 { short = true } else { save(s); dismiss() } }
                Button("Discard", role: .destructive) { dismiss() }
            }
        }.confirmationDialog("Too short to save", isPresented: $short) {
            Button("Save Anyway") { if let s = summary { save(s) }; dismiss() }
            Button("Discard", role: .destructive) { dismiss() }
        }
    }
    func make() -> PoseSession {
        PoseSession(user: db.me, exercise: exercise, reps: pose.reps, errors: pose.errors, score: pose.score,
                    seconds: Int(Date().timeIntervalSince(pose.started ?? Date())))
    }
    func save(_ session: PoseSession) {
        var s = session
        s.edited = summary != nil && s.reps != original
        s.shared = share && !db.suspended
        db.d.sessions.insert(s, at: 0)
        db.saveWorkout(s)
        if s.shared { db.d.posts.insert(Post(author: db.me, text: "\(s.reps) \(s.exercise) reps, form \(s.score)%", audience: "Friends", verified: !s.edited), at: 0) }
    }
}

struct History: View {
    @EnvironmentObject var db: Store
    @State var removing: UUID?
    var body: some View {
        List {
            ForEach(db.d.sessions.filter { $0.user == db.me }) { s in
                VStack(alignment: .leading) {
                    Text("\(s.date.formatted()) · \(s.exercise) · \(s.score)%")
                    Stepper("Reps: \(s.reps)\(s.edited ? " (edited)" : "")", value: Binding(get: { s.reps }, set: { edit(s, $0) }), in: 0...500)
                    Button("Delete", role: .destructive) { removing = s.id }.buttonStyle(.borderless)
                }
            }
        }.navigationTitle("Sessions")
        .confirmationDialog("Delete session?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("Delete", role: .destructive) { db.d.sessions.removeAll { $0.id == removing } }
        }
    }
    func edit(_ s: PoseSession, _ reps: Int) {
        guard let i = db.d.sessions.firstIndex(where: { $0.id == s.id }) else { return }
        db.d.sessions[i].reps = reps; db.d.sessions[i].edited = true
        // The shared post loses its AI-verified tag
        for j in db.d.posts.indices where db.d.posts[j].author == s.user && db.d.posts[j].verified && abs(db.d.posts[j].date.timeIntervalSince(s.date)) < 600 {
            db.d.posts[j].verified = false
        }
    }
}

struct Progress: View {
    @EnvironmentObject var db: Store
    @State var exercise = "Squat"
    @State var confirm = false
    var mine: [PoseSession] { db.d.sessions.filter { $0.user == db.me && $0.exercise == exercise } }
    var weeks: [(week: Date, score: Int, reps: Int)] {
        let limit = Calendar.current.date(byAdding: .weekOfYear, value: -8, to: Date())!
        let groups = Dictionary(grouping: mine.filter { $0.date > limit }) { Calendar.current.dateInterval(of: .weekOfYear, for: $0.date)!.start }
        return groups.map { (week: $0.key, score: $0.value.reduce(0) { $0 + $1.score } / $0.value.count, reps: $0.value.reduce(0) { $0 + $1.reps }) }
            .sorted { $0.week < $1.week }
    }
    var common: String? {
        mine.reduce(into: [String: Int]()) { r, s in r.merge(s.errors, uniquingKeysWith: +) }.max { $0.value < $1.value }?.key
    }
    var body: some View {
        List {
            Picker("Exercise", selection: $exercise) { ForEach(exercises, id: \.self) { Text($0) } }.pickerStyle(.segmented)
            if weeks.isEmpty { Text("Complete a few sessions to see your progress.") }
            else {
                Text("Average form score")
                Chart(weeks, id: \.week) { LineMark(x: .value("Week", $0.week), y: .value("Score", $0.score)); PointMark(x: .value("Week", $0.week), y: .value("Score", $0.score)) }.frame(height: 160)
                Text("Reps per week")
                Chart(weeks, id: \.week) { BarMark(x: .value("Week", $0.week, unit: .weekOfYear), y: .value("Reps", $0.reps)) }.frame(height: 160)
                if weeks.count > 1 { Text("Change vs previous week: \(weeks[weeks.count - 1].score - weeks[weeks.count - 2].score) points") }
                Text("Most common error: \(common ?? "none")")
                Text("Tip: \(common ?? "Keep a steady, controlled pace")")
                Button("Clear Form Progress", role: .destructive) { confirm = true }
            }
        }.navigationTitle("Form Progress")
        .confirmationDialog("Clear all sessions?", isPresented: $confirm) {
            Button("Clear", role: .destructive) { db.d.sessions.removeAll { $0.user == db.me } }
        }
    }
}
