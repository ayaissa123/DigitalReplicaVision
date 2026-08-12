//
//  DesignSystem.swift
//  DigitalReplicaVision
//
//  "Field" visual identity: warm stone ground, serif display type, plum
//  accent. Deliberately flat and quiet rather than glossy — this is meant
//  to read as a considered research instrument, not a screen.
//

import SwiftUI

extension Color {
    static let fieldStone = Color(red: 0.910, green: 0.886, blue: 0.839)
    static let fieldCard = Color(red: 0.984, green: 0.976, blue: 0.957)
    static let fieldInk = Color(red: 0.149, green: 0.129, blue: 0.098)
    static let fieldInkMuted = Color(red: 0.420, green: 0.388, blue: 0.333)
    static let fieldPlum = Color(red: 0.294, green: 0.227, blue: 0.471)
    static let fieldMoss = Color(red: 0.361, green: 0.420, blue: 0.259)
    static let fieldRust = Color(red: 0.635, green: 0.243, blue: 0.180)
}

// Lets `.fieldPlum` etc. resolve via dot-shorthand anywhere a `ShapeStyle`
// is expected (foregroundStyle, fill, tint), matching how system colors work.
extension ShapeStyle where Self == Color {
    static var fieldStone: Color { .fieldStone }
    static var fieldCard: Color { .fieldCard }
    static var fieldInk: Color { .fieldInk }
    static var fieldInkMuted: Color { .fieldInkMuted }
    static var fieldPlum: Color { .fieldPlum }
    static var fieldMoss: Color { .fieldMoss }
    static var fieldRust: Color { .fieldRust }
}

// MARK: - Typography

extension Font {
    static func fieldDisplay(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

/// Small letter-spaced label used above a block of content, e.g. "About this study".
struct FieldEyebrow: View {
    var title: String
    var color: Color = .fieldPlum

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

// MARK: - Background

/// Flat warm stone ground used behind every screen. Deliberately matte —
/// no gradients, no glass glow — so the app reads as tactile, not screen-y.
struct FieldBackground: View {
    var body: some View {
        Color.fieldStone.ignoresSafeArea()
    }
}

extension View {
    func fieldBackground() -> some View {
        background(FieldBackground())
    }
}

// MARK: - Card

/// Flat cream panel, used sparingly — most content sits directly on the
/// stone ground with typographic hierarchy instead of being boxed.
struct FieldCardBackground: ViewModifier {
    var padding: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.fieldCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.fieldInk.opacity(0.08), lineWidth: 1)
            )
    }
}

extension View {
    func fieldCard(padding: CGFloat = 18) -> some View {
        modifier(FieldCardBackground(padding: padding))
    }
}

/// Thin rule used to mark an editorial block (pull-quote style) instead of
/// boxing it — the leading-edge accent rule takes the place of a card.
struct FieldRuled: ViewModifier {
    func body(content: Content) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Rectangle()
                .fill(Color.fieldPlum)
                .frame(width: 2)
            content
        }
    }
}

extension View {
    func fieldRuled() -> some View {
        modifier(FieldRuled())
    }
}

/// Hairline divider tinted to sit quietly against the stone/cream ground.
struct FieldDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.fieldInk.opacity(0.10))
            .frame(height: 1)
    }
}

/// Centered title + detail used for empty/blocked states, replacing the
/// system ContentUnavailableView so it carries the same type identity.
struct StatusMessage: View {
    var title: String
    var detail: String

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.fieldDisplay(19))
                .foregroundStyle(.fieldInk)
            Text(detail)
                .font(.system(size: 13))
                .foregroundStyle(.fieldInkMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Buttons

struct FieldButtonStyle: ButtonStyle {
    var fill: Color = .fieldPlum
    var foreground: Color = .fieldCard

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 24)
            .padding(.vertical, 13)
            .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .foregroundStyle(foreground)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == FieldButtonStyle {
    static var fieldProminent: FieldButtonStyle { FieldButtonStyle() }
    static var fieldDanger: FieldButtonStyle { FieldButtonStyle(fill: .fieldRust, foreground: .fieldCard) }
}

/// Quiet text-only button for secondary actions ("Launch", "Select File").
struct FieldLinkButtonStyle: ButtonStyle {
    var color: Color = .fieldPlum

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == FieldLinkButtonStyle {
    static var fieldLink: FieldLinkButtonStyle { FieldLinkButtonStyle() }
}
