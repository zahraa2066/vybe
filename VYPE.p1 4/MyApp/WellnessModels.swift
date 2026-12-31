//
//  WellnessModels.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import Foundation
import SwiftUI

struct WellnessGoal: Identifiable, Codable {
    var id: String = UUID().uuidString
    var userId: String = "local_user"
    var name: String
    var category: GoalCategory
    var target: Double
    var unit: String
    var frequency: GoalFrequency
    var reminderTime: Date
    var currentProgress: Double = 0
    var archived: Bool = false
    
    var progressRatio: Double {
        guard target > 0 else { return 0 }
        return min(currentProgress / target, 1.0)
    }
    
    var percentage: Int {
        Int(progressRatio * 100)
    }
}

enum GoalCategory: String, CaseIterable, Codable {
    case movement = "Movement"
    case nutrition = "Nutrition"
    case wellness = "Wellness"
    
    var icon: String {
        switch self {
        case .movement: return "figure.walk"
        case .nutrition: return "drop"
        case .wellness: return "target"
        }
    }
}

enum GoalFrequency: String, CaseIterable, Codable {
    case daily = "Every day"
    case weekly = "Weekly"
    
    var shortLabel: String {
        self == .daily ? "Daily" : "Weekly"
    }
}

enum MoodType: String, CaseIterable, Codable {
    case low = "Low"
    case okay = "Okay"
    case good = "Good"
    case great = "Great"
    
    var emoji: String {
        switch self {
        case .low: return "😞"
        case .okay: return "😐"
        case .good: return "😊"
        case .great: return "😄"
        }
    }
}

struct DailyWellnessLog: Codable {
    var water: Int = 4
    var sleepHours: Double = 0
    var mood: MoodType = .good
    var habits: [String: Bool] = [
        "Exercise today": false,
        "Drink enough water": false,
        "Get enough sleep": false
    ]
}

struct DayWaterRecord: Identifiable, Codable {
    var id = UUID()
    let dayLetter: String
    let glasses: Int
}

extension Color {
    static let vybeBackground = Color(red: 0.96, green: 0.96, blue: 0.94)
    static let vybeCard = Color.white
    static let vybePrimary = Color(red: 0.18, green: 0.27, blue: 0.21)
    static let vybeTrack = Color(red: 0.88, green: 0.89, blue: 0.86)
    static let vybeInputBg = Color(red: 0.94, green: 0.94, blue: 0.92)
}
