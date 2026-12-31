//
//  BrowseGroupsView.swift
//  vybe
//
//  Created by fatema on 05/12/2026.
//

import SwiftUI

/// Figma "Browse Groups · Member".
struct BrowseGroupsView: View {
    @Environment(GroupStore.self) private var store
    @State private var search = ""
    @State private var interest: Interest?

    var body: some View {
        let results = store.visibleGroups(search: search, interest: interest)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Find your people. Move together.")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: "All", isSelected: interest == nil) { interest = nil }
                        ForEach(Interest.allCases) { item in
                            FilterChip(title: item.rawValue, isSelected: interest == item) { interest = item }
                        }
                    }
                }

                Text("Find your community · \(results.count) groups")
                    .font(.vybe(16, .semibold))
                    .foregroundStyle(VYBEColor.text)

                if results.isEmpty {
                    ContentUnavailableView("No groups match your search", systemImage: "magnifyingglass")
                } else {
                    ForEach(results) { group in
                        NavigationLink {
                            GroupDetailView(groupID: group.id)
                        } label: {
                            GroupCard(group: group)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(VYBELayout.screenMargin)
        }
        .vybeScreen()
        .searchable(text: $search, prompt: "Search groups")
        .navigationTitle("Browse Groups")
    }
}

struct GroupCard: View {
    @Environment(GroupStore.self) private var store
    let group: FitnessGroup

    var body: some View {
        let status = store.status(of: group)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(group.name).font(.vybe(16, .semibold)).foregroundStyle(VYBEColor.text)
                Spacer()
                if status == .member { Pill(text: "Joined") }
                if status == .requested { Pill(text: "Requested") }
                if status == .declined { Pill(text: "Declined") }
            }
            Text("\(group.interestText) · \(group.type.rawValue)")
                .font(.vybe(12, .medium))
                .foregroundStyle(VYBEColor.green)
            Text(group.description)
                .font(.vybe(13))
                .foregroundStyle(VYBEColor.subtext)
            Text("\(group.memberCount) members")
                .font(.vybe(12))
                .foregroundStyle(VYBEColor.subtext)
        }
        .vybeCard()
    }
}

#Preview {
    NavigationStack { BrowseGroupsView() }
        .environment(GroupStore())
}
