import XCTest
// If your teammates' real code is in the VYBE module, uncomment the next line
// and delete the "RULES" section below, then call their real functions instead.
// @testable import VYBE

// =====================================================================
// RULES (stand-ins written from the Feature List document)
// Replace each one with the real function from Zainab (Feature 4)
// or Fatema Altarifi (Feature 8) when you test their code.
// =====================================================================

enum RunRules {
    /// "A run shorter than 100 m or 1 minute cannot be saved."
    static func canSave(distanceM: Double, durationSec: Double) -> Bool {
        distanceM >= 100 && durationSec >= 60
    }

    /// "Within 50 m of the start point" to begin a race.
    static func canStartRace(distanceToStartM: Double) -> Bool {
        distanceToStartM <= 50
    }

    /// Friends see the route with the first and last 200 m trimmed.
    /// `cumulative` = distance from start (in metres) for every route point.
    static func trimmedIndices(cumulative: [Double], trimM: Double = 200) -> [Int] {
        guard let total = cumulative.last else { return [] }
        return cumulative.indices.filter {
            cumulative[$0] >= trimM && cumulative[$0] <= total - trimM
        }
    }

    /// Positive = ahead of the ghost, negative = behind. Seconds.
    static func gapSeconds(ghostElapsed: Double, myElapsed: Double) -> Double {
        ghostElapsed - myElapsed
    }
}

enum CoachRules {
    struct Exercise { var sets: Int; var reps: Int; var weight: Double }
    struct Workout { var exercises: [Exercise] }

    /// "A plan needs at least one workout with at least one exercise."
    static func planIsValid(_ workouts: [Workout]) -> Bool {
        workouts.contains { !$0.exercises.isEmpty }
    }

    /// "The start date cannot be in the past."
    static func startDateValid(_ date: Date, now: Date = Date()) -> Bool {
        Calendar.current.startOfDay(for: date) >= Calendar.current.startOfDay(for: now)
    }

    /// "Feedback cannot be empty (1-500 characters)."
    static func feedbackValid(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return (1...500).contains(t.count)
    }

    /// "Needs support" = no workouts this week.
    static func needsSupport(workoutsThisWeek: Int) -> Bool {
        workoutsThisWeek == 0
    }

    /// "Assigning the same active plan twice shows a warning."
    static func isDuplicateAssignment(activePlanIds: [String], newPlanId: String) -> Bool {
        activePlanIds.contains(newPlanId)
    }
}

// =====================================================================
// FEATURE 4 TESTS: Run Recording, Route Map & Run Race
// =====================================================================

final class Feature4RunTests: XCTestCase {

    func testRunTooShortInDistanceCannotBeSaved() {
        XCTAssertFalse(RunRules.canSave(distanceM: 99, durationSec: 300))
    }

    func testRunTooShortInTimeCannotBeSaved() {
        XCTAssertFalse(RunRules.canSave(distanceM: 500, durationSec: 59))
    }

    func testRunAtExactLimitCanBeSaved() {
        XCTAssertTrue(RunRules.canSave(distanceM: 100, durationSec: 60))
    }

    func testRaceStartsWithin50m() {
        XCTAssertTrue(RunRules.canStartRace(distanceToStartM: 50))
        XCTAssertTrue(RunRules.canStartRace(distanceToStartM: 10))
    }

    func testRaceBlockedBeyond50m() {
        XCTAssertFalse(RunRules.canStartRace(distanceToStartM: 51))
    }

    func testSharedRouteTrimsFirstAndLast200m() {
        // points every 100 m along a 1000 m run
        let cumulative = stride(from: 0.0, through: 1000.0, by: 100.0).map { $0 }
        let kept = RunRules.trimmedIndices(cumulative: cumulative)
        let keptDistances = kept.map { cumulative[$0] }
        XCTAssertEqual(keptDistances.first, 200)
        XCTAssertEqual(keptDistances.last, 800)
        XCTAssertFalse(keptDistances.contains(0))
        XCTAssertFalse(keptDistances.contains(1000))
    }

    func testVeryShortRouteTrimsToNothing() {
        let cumulative: [Double] = [0, 100, 300]
        XCTAssertTrue(RunRules.trimmedIndices(cumulative: cumulative).isEmpty)
    }

    func testGhostGapAheadAndBehind() {
        // ghost reached the point at 100 s, I reached it at 88 s -> 12 s ahead
        XCTAssertEqual(RunRules.gapSeconds(ghostElapsed: 100, myElapsed: 88), 12)
        // I reached it at 110 s -> 10 s behind
        XCTAssertEqual(RunRules.gapSeconds(ghostElapsed: 100, myElapsed: 110), -10)
    }
}

// =====================================================================
// FEATURE 8 TESTS: Coach Training Plans, Members & Feedback
// =====================================================================

final class Feature8CoachTests: XCTestCase {

    func testPlanWithNoWorkoutsIsInvalid() {
        XCTAssertFalse(CoachRules.planIsValid([]))
    }

    func testPlanWithEmptyWorkoutIsInvalid() {
        XCTAssertFalse(CoachRules.planIsValid([.init(exercises: [])]))
    }

    func testPlanWithOneExerciseIsValid() {
        let w = CoachRules.Workout(exercises: [.init(sets: 3, reps: 10, weight: 40)])
        XCTAssertTrue(CoachRules.planIsValid([w]))
    }

    func testStartDateInPastIsInvalid() {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        XCTAssertFalse(CoachRules.startDateValid(yesterday))
    }

    func testStartDateTodayAndFutureAreValid() {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        XCTAssertTrue(CoachRules.startDateValid(Date()))
        XCTAssertTrue(CoachRules.startDateValid(tomorrow))
    }

    func testEmptyFeedbackIsInvalid() {
        XCTAssertFalse(CoachRules.feedbackValid(""))
        XCTAssertFalse(CoachRules.feedbackValid("    \n  "))
    }

    func testFeedbackLengthLimits() {
        XCTAssertTrue(CoachRules.feedbackValid("a"))
        XCTAssertTrue(CoachRules.feedbackValid(String(repeating: "a", count: 500)))
        XCTAssertFalse(CoachRules.feedbackValid(String(repeating: "a", count: 501)))
    }

    func testNeedsSupportFilter() {
        XCTAssertTrue(CoachRules.needsSupport(workoutsThisWeek: 0))
        XCTAssertFalse(CoachRules.needsSupport(workoutsThisWeek: 1))
    }

    func testDuplicatePlanAssignmentIsDetected() {
        XCTAssertTrue(CoachRules.isDuplicateAssignment(activePlanIds: ["p1", "p2"], newPlanId: "p2"))
        XCTAssertFalse(CoachRules.isDuplicateAssignment(activePlanIds: ["p1"], newPlanId: "p3"))
    }
}
