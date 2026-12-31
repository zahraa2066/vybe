//
//  WellnessProgressView.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import SwiftUI

struct WellnessProgressView: View {
    @ObservedObject var vm: WellnessViewModel
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Wellness Progress")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.vybePrimary)
                    Text("Small habits make a big difference.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                VStack(alignment: .leading, spacing: 14) {
                    Text("Today's progress")
                        .font(.headline)
                        .foregroundColor(.vybePrimary)
                    
                    ProgressMetricRow(
                        label: "Water · \(vm.todayLog.water) of \(vm.waterTarget) glasses",
                        progress: Double(vm.todayLog.water) / Double(max(vm.waterTarget, 1))
                    )
                    
                    let sleepDisplay = vm.todayLog.sleepHours > 0 ? Int(vm.todayLog.sleepHours) : 7
                    ProgressMetricRow(
                        label: "Sleep · \(sleepDisplay) of \(Int(vm.sleepTarget)) hours",
                        progress: Double(sleepDisplay) / max(vm.sleepTarget, 1)
                    )
                    
                    ProgressMetricRow(
                        label: "Mindful minutes · 5 of 10",
                        progress: 0.5
                    )
                }
                .padding()
                .background(Color.vybeCard)
                .cornerRadius(16)
                
                VStack(alignment: .leading, spacing: 14) {
                    Text("Water intake · Past 7 days")
                        .font(.headline)
                        .foregroundColor(.vybePrimary)
                    Text("Glasses per day · Daily goal: \(vm.waterTarget)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(vm.weeklyWater) { item in
                            VStack(spacing: 6) {
                                Text("\(item.glasses)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.vybePrimary)
                                    .frame(height: max(CGFloat(item.glasses) * 11, 12))
                                
                                Text(item.dayLetter)
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 125, alignment: .bottom)
                    .padding(.top, 8)
                    
                    Text("Goal met on \(vm.goalsMetCount) of 7 days.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.vybeCard)
                .cornerRadius(16)
                
                VStack(spacing: 12) {
                    NavigationLink(destination: DailyWellnessView(vm: vm)) {
                        MenuRowCard(icon: "heart", title: "Daily Wellness", subtitle: "Log water, sleep, mood and habits")
                    }
                    
                    NavigationLink(destination: MyGoalsView(vm: vm)) {
                        MenuRowCard(icon: "target", title: "Manage wellness goals", subtitle: "Edit your daily targets")
                    }
                }
            }
            .padding()
        }
        .background(Color.vybeBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}
