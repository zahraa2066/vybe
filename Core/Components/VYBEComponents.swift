//
//  VYBEComponents.swift
//  vybe
//
//  Created by fatema on 05/12/2026.
//

import SwiftUI

// MARK: - Buttons

/// Solid green button (Figma: height 50, radius 16, white Medium 16).
struct PrimaryButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.vybe(16, .medium))
                .frame(maxWidth: .infinity)
                .frame(height: VYBELayout.buttonHeight)
                .foregroundStyle(Color.white)
                .background(VYBEColor.green.opacity(isEnabled ? 1 : 0.4),
                            in: RoundedRectangle(cornerRadius: VYBELayout.cornerButton))
        }
        .disabled(!isEnabled)
    }
}

struct OutlineButton: View {
    let title: String
    /// Red button for delete / remove / leave actions.
    var isDestructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.vybe(16, .medium))
                .frame(maxWidth: .infinity)
                .frame(height: VYBELayout.buttonHeight)
                .foregroundStyle(isDestructive ? VYBEColor.error : VYBEColor.green)
                .overlay(RoundedRectangle(cornerRadius: VYBELayout.cornerButton)
                    .stroke(isDestructive ? VYBEColor.error : VYBEColor.border, lineWidth: 1))
        }
    }
}

// MARK: - Fields

struct FieldError: View {
    let message: String?

    var body: some View {
        if let message {
            Text(message)
                .font(.vybe(12))
                .foregroundStyle(VYBEColor.error)
        }
    }
}

/// Label + one-line input + optional error (invalid fields are outlined in red).
struct VYBETextField: View {
    let label: String
    var placeholder = ""
    @Binding var text: String
    var error: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.vybe(14, .medium)).foregroundStyle(VYBEColor.text)
            TextField(placeholder, text: $text)
                .font(.vybe(14))
                .padding(.horizontal, 14)
                .frame(height: VYBELayout.fieldHeight)
                .background(Color.white, in: RoundedRectangle(cornerRadius: VYBELayout.cornerField))
                .overlay(RoundedRectangle(cornerRadius: VYBELayout.cornerField)
                    .stroke(error == nil ? VYBEColor.border : VYBEColor.error, lineWidth: 1))
            FieldError(message: error)
        }
    }
}

/// Label + multi-line input with an optional character counter.
struct VYBETextArea: View {
    let label: String
    var placeholder = ""
    @Binding var text: String
    var error: String? = nil
    var limit: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.vybe(14, .medium)).foregroundStyle(VYBEColor.text)
            TextEditor(text: $text)
                .font(.vybe(14))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 110)
                .background(Color.white, in: RoundedRectangle(cornerRadius: VYBELayout.cornerField))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .font(.vybe(14))
                            .foregroundStyle(VYBEColor.subtext)
                            .padding(.horizontal, 13)
                            .padding(.top, 16)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: VYBELayout.cornerField)
                    .stroke(error == nil ? VYBEColor.border : VYBEColor.error, lineWidth: 1))
            HStack {
                FieldError(message: error)
                Spacer()
                if let limit {
                    Text("\(text.count)/\(limit)")
                        .font(.vybe(12))
                        .foregroundStyle(VYBEColor.subtext)
                }
            }
        }
    }
}

// MARK: - Small pieces

/// Filter / interest chip. Selected = #D8D7C7, unselected = white.
struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.vybe(13, .medium))
                .foregroundStyle(VYBEColor.text)
                .padding(.horizontal, 14)
                .frame(height: VYBELayout.chipHeight)
                .background(isSelected ? VYBEColor.tile : Color.white, in: Capsule())
                .overlay(Capsule().stroke(VYBEColor.border, lineWidth: isSelected ? 0 : 1))
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Small rounded label, e.g. "Approved" or "Joined".
struct Pill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.vybe(11, .semibold))
            .foregroundStyle(VYBEColor.green)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(VYBEColor.pendingTint, in: Capsule())
    }
}

/// Number + caption tile (e.g. "24 / Members").
struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.vybe(24, .bold)).foregroundStyle(VYBEColor.green)
            Text(label).font(.vybe(12)).foregroundStyle(VYBEColor.subtext)
        }
        .vybeCard()
    }
}

/// Horizontal progress bar (track #D8D7C7, fill #2E4A39).
struct ProgressBar: View {
    let progress: Double   // 0...1

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(VYBEColor.tile)
                Capsule().fill(VYBEColor.green).frame(width: geo.size.width * progress)
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}

/// Circle with the person's initials ("Alex Morgan" -> "AM").
struct AvatarInitials: View {
    let name: String
    var size: CGFloat = 44

    private var initials: String {
        String(name.split(separator: " ").prefix(2).compactMap { $0.first })
    }

    var body: some View {
        Text(initials)
            .font(.vybe(size * 0.36, .semibold))
            .foregroundStyle(VYBEColor.green)
            .frame(width: size, height: size)
            .background(VYBEColor.tile, in: Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Modifiers

extension View {
    /// White rounded card with a thin outline.
    func vybeCard() -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: VYBELayout.cornerCard))
            .overlay(RoundedRectangle(cornerRadius: VYBELayout.cornerCard)
                .stroke(VYBEColor.cardStroke, lineWidth: 1))
    }

    /// Standard screen background (#FCFCFC).
    func vybeScreen() -> some View {
        background(VYBEColor.background.ignoresSafeArea())
    }
}
