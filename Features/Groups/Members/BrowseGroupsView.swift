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
    @State private var showCreate = false
    @State private var interest: Interest?
    /// Show only the groups the member has joined.
    @State private var joinedOnly = false

    var body: some View {
        let results = store.visibleGroups(search: search, interest: interest, joinedOnly: joinedOnly)
        let unread = store.notices.unreadCount

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Find your people. Move together.")
                    .font(.vybe(14))
                    .foregroundStyle(VYBEColor.subtext)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: "All", isSelected: interest == nil && !joinedOnly) {
                            interest = nil
                            joinedOnly = false
                        }
                        FilterChip(title: "My Groups", isSelected: joinedOnly) {
                            joinedOnly = true
                            interest = nil
                        }
                        ForEach(Interest.allCases) { item in
                            FilterChip(title: item.rawValue, isSelected: interest == item) {
                                interest = item
                                joinedOnly = false
                            }
                        }
                    }
                }

                Text(joinedOnly ? "Your groups · \(results.count)" : "Find your community · \(results.count) groups")
                    .font(.vybe(16, .semibold))
                    .foregroundStyle(VYBEColor.text)

                if results.isEmpty {
                    if joinedOnly && search.trimmed.isEmpty {
                        ContentUnavailableView("You haven't joined any groups yet", systemImage: "person.3",
                                               description: Text("Tap All to find a group to join."))
                    } else {
                        ContentUnavailableView("No groups match your search", systemImage: "magnifyingglass")
                    }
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
        .searchable(text: $search, prompt: "Search groups, interests or coaches")
        .navigationTitle("Browse Groups")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if store.isCoach {
                    Button { showCreate = true } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add Group")
                }
                if !store.isCoach {
                    NavigationLink { MemberFeedbackView(memberID: store.currentMemberID) } label: { Image(systemName: "text.bubble") }
                }
                NavigationLink {
                    NoticesView()
                } label: {
                    Image(systemName: unread > 0 ? "bell.badge.fill" : "bell")
                }
            }
        }
        .sheet(isPresented: $showCreate) {
            NavigationStack { CreateGroupView() }
        }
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
                if store.canManage(group) { Pill(text: "Manage Group") }
                else if status == .member { Pill(text: "Joined") }
                if !store.canManage(group) && status == .requested { Pill(text: "Requested") }
                if !store.canManage(group) && status == .declined { Pill(text: "Declined") }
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
        .environment(CoachStore())
}
