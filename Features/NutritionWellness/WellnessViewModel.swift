//
//  WellnessViewModel.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import Foundation
import Combine
import CoreMotion

@MainActor
class WellnessViewModel: ObservableObject {
    @Published var goals: [WellnessGoal] = []
    @Published var todayLog = DailyWellnessLog()
    @Published var sleepInputText: String = ""
    @Published var weeklyWater: [DayWaterRecord] = [
        DayWaterRecord(dayLetter: "F", glasses: 6),
        DayWaterRecord(dayLetter: "S", glasses: 8),
        DayWaterRecord(dayLetter: "S", glasses: 7),
        DayWaterRecord(dayLetter: "M", glasses: 8),
        DayWaterRecord(dayLetter: "T", glasses: 8),
        DayWaterRecord(dayLetter: "W", glasses: 6),
        DayWaterRecord(dayLetter: "T", glasses: 4)
    ]
    @Published var errorMessage: String?
    @Published var todaySteps: Double = 6500
    @Published var weeklyWorkouts: Double = 4
    
    private let pedometer = CMPedometer()
    private let goalsKey = "vybe_saved_goals"
    private let logKey = "vybe_today_log"
    private let waterKey = "vybe_weekly_water"
    
    var waterTarget: Int {
        Int(goals.first(where: { $0.unit.lowercased().contains("glass") })?.target ?? 8)
    }
    
    var sleepTarget: Double {
        goals.first(where: { $0.unit.lowercased().contains("hour") })?.target ?? 8
    }
    
    var goalsMetCount: Int {
        weeklyWater.filter { $0.glasses >= waterTarget }.count
    }
    
    init() {
        loadLocalData()
        fetchTodaySteps()
    }
    
    func loadLocalData() {
        if let savedGoalsData = UserDefaults.standard.data(forKey: goalsKey),
           let decodedGoals = try? JSONDecoder().decode([WellnessGoal].self, from: savedGoalsData),
           !decodedGoals.isEmpty {
            goals = decodedGoals
        } else {
            goals = [
                WellnessGoal(name: "Daily steps", category: .movement, target: 10000, unit: "steps", frequency: .daily, reminderTime: Date(), currentProgress: todaySteps),
                WellnessGoal(name: "Workouts", category: .movement, target: 5, unit: "workouts", frequency: .weekly, reminderTime: Date(), currentProgress: weeklyWorkouts),
                WellnessGoal(name: "Drink more water", category: .nutrition, target: 8, unit: "glasses", frequency: .daily, reminderTime: Date(), currentProgress: Double(todayLog.water))
            ]
            saveGoalsLocally()
        }
        
        if let savedLogData = UserDefaults.standard.data(forKey: logKey),
           let decodedLog = try? JSONDecoder().decode(DailyWellnessLog.self, from: savedLogData) {
            todayLog = decodedLog
            if decodedLog.sleepHours > 0 {
                sleepInputText = String(format: "%.0f", decodedLog.sleepHours)
            }
        }
        
        if let savedWaterData = UserDefaults.standard.data(forKey: waterKey),
           let decodedWater = try? JSONDecoder().decode([DayWaterRecord].self, from: savedWaterData) {
            weeklyWater = decodedWater
        }
        
        syncDynamicProgress()
    }
    
    func fetchTodaySteps() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        let startOfDay = Calendar.current.startOfDay(for: Date())
        pedometer.queryPedometerData(from: startOfDay, to: Date()) { [weak self] data, _ in
            guard let steps = data?.numberOfSteps.doubleValue else { return }
            Task { @MainActor in
                self?.todaySteps = steps
                self?.syncDynamicProgress()
            }
        }
    }
    
    func syncDynamicProgress() {
        for index in goals.indices {
            let unit = goals[index].unit.lowercased()
            if unit.contains("step") {
                goals[index].currentProgress = max(goals[index].currentProgress, todaySteps)
            } else if unit.contains("workout") {
                goals[index].currentProgress = max(goals[index].currentProgress, weeklyWorkouts)
            } else if unit.contains("glass") {
                goals[index].currentProgress = Double(todayLog.water)
            }
        }
    }
    
    func addWaterGlass() {
        guard todayLog.water < 30 else { return }
        todayLog.water += 1
        if !weeklyWater.isEmpty {
            weeklyWater[weeklyWater.count - 1] = DayWaterRecord(dayLetter: weeklyWater.last!.dayLetter, glasses: todayLog.water)
        }
        saveLogLocally()
        syncDynamicProgress()
    }
    
    func setGoalProgress(_ goal: WellnessGoal, newValue: Double) {
        guard let idx = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        let clamped = max(0, newValue)
        goals[idx].currentProgress = clamped
        if goals[idx].unit.lowercased().contains("glass") {
            todayLog.water = min(30, Int(clamped))
            if !weeklyWater.isEmpty {
                weeklyWater[weeklyWater.count - 1] = DayWaterRecord(
                    dayLetter: weeklyWater.last!.dayLetter,
                    glasses: todayLog.water
                )
            }
            saveLogLocally()
        }
        saveGoalsLocally()
    }
    
    func addGoalProgress(_ goal: WellnessGoal, amount: Double) {
        setGoalProgress(goal, newValue: goal.currentProgress + amount)
    }
    
    func saveDailyLog() -> Bool {
        let sleepVal = Double(sleepInputText) ?? todayLog.sleepHours
        guard sleepVal >= 0 && sleepVal <= 24 else {
            errorMessage = "Sleep must be between 0 and 24 hours."
            return false
        }
        todayLog.sleepHours = sleepVal
        saveLogLocally()
        syncDynamicProgress()
        return true
    }
    
    func createGoal(name: String, category: GoalCategory, target: Double, unit: String, frequency: GoalFrequency, reminderTime: Date) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 && trimmed.count <= 40 else {
            errorMessage = "Goal name must be 2-40 characters."
            return false
        }
        guard target > 0 else {
            errorMessage = "Target must be greater than 0."
            return false
        }
        guard goals.filter({ !$0.archived }).count < 10 else {
            errorMessage = "Maximum 10 active goals allowed."
            return false
        }
        guard !goals.contains(where: { !$0.archived && $0.name.lowercased() == trimmed.lowercased() }) else {
            errorMessage = "Duplicate goal name."
            return false
        }
        
        let newGoal = WellnessGoal(
            name: trimmed,
            category: category,
            target: target,
            unit: unit,
            frequency: frequency,
            reminderTime: reminderTime
        )
        goals.append(newGoal)
        saveGoalsLocally()
        return true
    }
    
    func updateGoal(_ updated: WellnessGoal) -> Bool {
        let trimmed = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 && trimmed.count <= 40, updated.target > 0 else {
            errorMessage = "Invalid goal details."
            return false
        }
        if let idx = goals.firstIndex(where: { $0.id == updated.id }) {
            goals[idx] = updated
            saveGoalsLocally()
        }
        return true
    }
    
    func deleteGoal(_ goal: WellnessGoal) {
        goals.removeAll { $0.id == goal.id }
        saveGoalsLocally()
    }
    
    private func saveGoalsLocally() {
        if let encoded = try? JSONEncoder().encode(goals) {
            UserDefaults.standard.set(encoded, forKey: goalsKey)
        }
    }
    
    private func saveLogLocally() {
        if let encodedLog = try? JSONEncoder().encode(todayLog) {
            UserDefaults.standard.set(encodedLog, forKey: logKey)
        }
        if let encodedWater = try? JSONEncoder().encode(weeklyWater) {
            UserDefaults.standard.set(encodedWater, forKey: waterKey)
        }
    }
}
