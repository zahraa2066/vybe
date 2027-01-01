//
//  DailyWellnessView.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import SwiftUI

struct DailyWellnessView: View {
    @ObservedObject var vm: WellnessViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showSavedAlert = false
    
    let habitTitles = ["Exercise today", "Drink enough water", "Get enough sleep"]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Daily Wellness")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.vybePrimary)
                    Text("Small habits make a big difference.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "cup.and.saucer")
                            .font(.title3)
                            .foregroundColor(.vybePrimary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Water Intake")
                                .font(.headline)
                            Text("\(vm.todayLog.water) of \(vm.waterTarget) glasses")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(action: { vm.addWaterGlass() }) {
                            Image(systemName: "plus.circle")
                                .font(.title2)
                                .foregroundColor(.vybePrimary)
                        }
                    }
                    
                    ProgressBarView(progress: Double(vm.todayLog.water) / Double(max(vm.waterTarget, 1)))
                }
                .padding()
                .background(Color.vybeCard)
                .cornerRadius(16)
                
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "moon")
                            .font(.title3)
                            .foregroundColor(.vybePrimary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sleep")
                                .font(.headline)
                            Text("Hours slept last night")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    TextField("Enter sleep duration", text: $vm.sleepInputText)
                        .keyboardType(.decimalPad)
                        .padding(14)
                        .background(Color.vybeInputBg)
                        .cornerRadius(12)
                }
                .padding()
                .background(Color.vybeCard)
                .cornerRadius(16)
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("How are you feeling?")
                        .font(.headline)
                        .foregroundColor(.vybePrimary)
                    
                    HStack(spacing: 10) {
                        ForEach(MoodType.allCases, id: \.self) { mood in
                            Button(action: { vm.todayLog.mood = mood }) {
                                VStack(spacing: 6) {
                                    Text(mood.emoji)
                                        .font(.system(size: 26))
                                    Text(mood.rawValue)
                                        .font(.caption)
                                        .foregroundColor(.primary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.vybeCard)
                                .cornerRadius(14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(vm.todayLog.mood == mood ? Color.vybePrimary : Color.clear, lineWidth: 2)
                                )
                            }
                        }
                    }
                }
                
                VStack(alignment: .leading, spacing: 10) {
                    Text("Daily Habits")
                        .font(.headline)
                        .foregroundColor(.vybePrimary)
                    
                    ForEach(habitTitles, id: \.self) { title in
                        let isChecked = vm.todayLog.habits[title] ?? false
                        Button(action: {
                            vm.todayLog.habits[title] = !isChecked
                        }) {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(isChecked ? Color.vybePrimary : Color.gray.opacity(0.45))
                                    .frame(width: 14, height: 14)
                                Text(title)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                                Spacer()
                            }
                            .padding()
                            .background(Color.vybeCard)
                            .cornerRadius(14)
                        }
                    }
                }
                
                Button(action: {
                    if vm.saveDailyLog() {
                        showSavedAlert = true
                    }
                }) {
                    Text("Save Wellness Log")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.vybePrimary)
                        .cornerRadius(16)
                }
                .padding(.top, 6)
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .alert("Saved", isPresented: $showSavedAlert) {
            Button("OK") { dismiss() }
        } message: {
            Text("Your daily wellness log has been saved.")
        }
    }
}

