//
//  DesignSystem.swift
//  DigitalReplicaVision
//
//  Shared colors, materials and component styles used across every screen
//  so the app reads as one consistent product instead of default SwiftUI.
//

import SwiftUI

extension Color {
    static let brandPrimary = Color(red: 0.48, green: 0.38, blue: 0.98)
    static let brandSecondary = Color(red: 0.30, green: 0.76, blue: 0.98)
    static let brandSuccess = Color(red: 0.30, green: 0.85, blue: 0.62)
    static let brandDanger = Color(red: 0.98, green: 0.36, blue: 0.42)
}

// Lets `.brandPrimary` etc. resolve via dot-shorthand anywhere a `ShapeStyle`
// is expected (foregroundStyle, fill, tint), matching how system colors work.
extension ShapeStyle where Self == Color {
    static var brandPrimary: Color { .brandPrimary }
    static var brandSecondary: Color { .brandSecondary }
    static var brandSuccess: Color { .brandSuccess }
    static var brandDanger: Color { .brandDanger }
}

extension LinearGradient {
    static let brand = LinearGradient(
        colors: [.brandPrimary, .brandSecondary],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    static let brandDanger = LinearGradient(
        colors: [.brandDanger, Color(red: 0.98, green: 0.55, blue: 0.32)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

// MARK: - Card

/// Frosted glass panel used to group content on every screen.
struct CardBackground: ViewModifier {
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 1)
            )
    }
}

extension View {
    func cardStyle(padding: CGFloat = 20) -> some View {
        modifier(CardBackground(padding: padding))
    }
}

// MARK: - Hero icon badge

/// The large circular gradient badge used at the top of most screens.
struct HeroBadge: View {
    var systemImage: String
    var gradient: LinearGradient = .brand
    var diameter: CGFloat = 108

    var body: some View {
        ZStack {
            Circle()
                .fill(gradient)
                .frame(width: diameter, height: diameter)
                .shadow(color: .brandPrimary.opacity(0.35), radius: 20, y: 10)
            Image(systemName: systemImage)
                .font(.system(size: diameter * 0.42, weight: .medium))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Buttons

struct GradientButtonStyle: ButtonStyle {
    var gradient: LinearGradient = .brand
    var tintColor: Color = .brandPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
            .background(gradient, in: Capsule())
            .foregroundStyle(.white)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .shadow(color: tintColor.opacity(0.35), radius: 14, y: 6)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == GradientButtonStyle {
    static var brandProminent: GradientButtonStyle { GradientButtonStyle() }
    static var dangerProminent: GradientButtonStyle { GradientButtonStyle(gradient: .brandDanger, tintColor: .brandDanger) }
}

// MARK: - Background

/// Ambient tinted-glass backdrop used behind every screen: keeps the
/// system's translucent window material, with soft brand-color glows on top.
struct AppBackground: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.thinMaterial)
            LinearGradient(
                colors: [.brandPrimary.opacity(0.22), .brandSecondary.opacity(0.14), .clear],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            RadialGradient(colors: [.brandPrimary.opacity(0.32), .clear], center: .topLeading, startRadius: 20, endRadius: 480)
            RadialGradient(colors: [.brandSecondary.opacity(0.26), .clear], center: .bottomTrailing, startRadius: 20, endRadius: 520)
        }
        .ignoresSafeArea()
    }
}

extension View {
    func appBackground() -> some View {
        background(AppBackground())
    }
}

// MARK: - Section label

struct SectionLabel: View {
    var title: String
    var systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.title3.bold())
            .foregroundStyle(.primary)
    }
}
