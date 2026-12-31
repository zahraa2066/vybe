//
//  WellnessComponents.swift
//  MyApp
//
//  Created by BP-36-201-13 on 05/12/2026.
//
import SwiftUI

struct ProgressBarView: View {
    let progress: Double
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.vybeTrack)
                    .frame(height: 6)
                Capsule()
                    .fill(Color.vybePrimary)
                    .frame(width: geo.size.width * min(max(progress, 0), 1), height: 6)
            }
        }
        .frame(height: 6)
    }
}

struct ProgressMetricRow: View {
    let label: String
    let progress: Double
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.primary)
            ProgressBarView(progress: progress)
        }
    }
}

struct MenuRowCard: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.vybePrimary)
                .frame(width: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color.vybeCard)
        .cornerRadius(16)
    }
}

struct FormFieldBox<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.vybePrimary)
            
            content
                .padding(14)
                .background(Color.vybeCard)
                .cornerRadius(12)
        }
    }
}

struct MainWellnessTabView: View {
    @StateObject private var vm = WellnessViewModel()
    
    var body: some View {
        TabView {
            NavigationStack {
                DailyWellnessView(vm: vm)
            }
            .tabItem {
                Label("Home", systemImage: "house")
            }
            
            NavigationStack {
                WellnessProgressView(vm: vm)
            }
            .tabItem {
                Label("Activity", systemImage: "checkmark.square")
            }

            NutritionRootView()
                .tabItem {
                    Label("Nutrition", systemImage: "fork.knife")
                }

            NavigationStack {
                MyGoalsView(vm: vm)
            }
            .tabItem {
                Label("Profile", systemImage: "person")
            }
        }
        .tint(.vybePrimary)
    }
}

