//
//  ScenarioView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//
//  The immersive "grocery shopping" experience, built to the Claude Design
//  mockups (Vision Pro Supermarket): warm-grey aisle, frosted-glass reasoning
//  panel with a Woolworths-green border, wire trolley + hands head-locked in
//  the lower field of view, one gold-glowing shelf section per step. Apple
//  Intelligence (FoundationModels) generates the five reasoning steps on-device.
//

import SwiftUI
import RealityKit
import FoundationModels
import RealityKitContent
import UIKit

// MARK: - Scenario menu (2D window)

struct ScenariosMenuView: View {

    @EnvironmentObject var appState: AppState
    @Environment(\.openImmersiveSpace) var openImmersiveSpace

    var body: some View {
        NavigationStack {
            Group {
                if !appState.hasGeneratedProfile {
                    StatusMessage(title: "Generate your profile first", detail: "Go to the Profile tab and generate the digital replica first.")
                } else if !appState.hasCompletedPreSurvey {
                    PaperSurveyView(phase: .pre)
                        .environmentObject(appState)
                } else if appState.hasCompletedScenario && !appState.hasCompletedPostSurvey {
                    PaperSurveyView(phase: .post)
                        .environmentObject(appState)
                } else if !appState.hasCompletedScenario {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Choose a scenario")
                                    .font(.fieldDisplay(28))
                                    .foregroundStyle(.fieldInk)
                                Text("Select the experience you would like to explore. Put the headset into full immersion when it opens.")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.fieldInkMuted)
                            }
                            .padding(.top, 20)

                            ForEach(ScenarioType.allCases) { scenario in
                                ScenarioCard(scenario: scenario) {
                                    Task { await launch(scenario) }
                                }
                            }
                        }
                        .padding(28)
                        .frame(maxWidth: 640)
                    }
                } else {
                    StatusMessage(title: "Session complete", detail: "Both surveys completed. Please proceed to Delete Data.")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .fieldBackground()
            .navigationTitle("Experience")
        }
    }

    private func launch(_ scenario: ScenarioType) async {
        print("[Scenario] launch() called for \(scenario.rawValue)")
        appState.selectedScenario = scenario
        let result = await openImmersiveSpace(id: "PersonaSpace")
        print("[Scenario] openImmersiveSpace returned: \(result)")
        switch result {
        case .opened:            break
        case .userCancelled:     break
        case .error:
            appState.errorMessage = "Couldn't open the immersive scenario. Make sure no other immersive space is open, then try again."
        @unknown default:
            appState.errorMessage = "Couldn't open the immersive scenario."
        }
    }
}

struct ScenarioCard: View {
    let scenario: ScenarioType
    let onLaunch: () -> Void
    var body: some View {
        Button(action: onLaunch) {
            HStack(spacing: 16) {
                Image(systemName: scenario.icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.fieldPlum)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(scenario.rawValue)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.fieldInk)
                    Text(scenario.description)
                        .font(.system(size: 13))
                        .foregroundStyle(.fieldInkMuted)
                }
                Spacer()
                Text("Launch \u{2192}")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.fieldPlum)
            }
            .frame(maxWidth: 600)
            .fieldCard()
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
    }
}

// MARK: - Mockup palette (Vision Pro Supermarket)

private let wgGreen      = UIColor(red: 0.0,   green: 0.51,  blue: 0.28,  alpha: 1.0)   // #008248
private let btnRed       = UIColor(red: 0.812, green: 0.278, blue: 0.216, alpha: 1.0)   // #cf4737
// The mockup aisle is near-white and airy — a flat, brightly-lit illustration.
private let aisleWhite   = UIColor(red: 0.965, green: 0.973, blue: 0.965, alpha: 1.0)
private let ceilingWhite = UIColor(red: 0.980, green: 0.984, blue: 0.980, alpha: 1.0)
private let floorWhite   = UIColor(red: 0.957, green: 0.965, blue: 0.957, alpha: 1.0)
private let floorLine     = UIColor(red: 0.870, green: 0.890, blue: 0.878, alpha: 1.0)
private let shelfFrame   = UIColor(red: 0.928, green: 0.936, blue: 0.928, alpha: 1.0)
private let boardWhite   = UIColor(red: 0.985, green: 0.985, blue: 0.982, alpha: 1.0)
private let hazeWhite    = UIColor(red: 0.945, green: 0.957, blue: 0.949, alpha: 1.0)   // #f1f4f2
private let hlGold       = UIColor(red: 0.957, green: 0.769, blue: 0.188, alpha: 1.0)   // #F4C430
private let titleInk     = UIColor(red: 0.102, green: 0.102, blue: 0.102, alpha: 1.0)   // #1A1A1A
private let bodyInk      = UIColor(red: 0.176, green: 0.176, blue: 0.176, alpha: 1.0)   // #2D2D2D
private let subInk       = UIColor(red: 0.353, green: 0.373, blue: 0.361, alpha: 1.0)   // #5A5F5C
private let chrome       = UIColor(red: 0.80,  green: 0.83,  blue: 0.86,  alpha: 1.0)
private let skinTone     = UIColor(red: 0.93,  green: 0.75,  blue: 0.62,  alpha: 1.0)

/// Desaturated pastel product hues, one family per shelf section — matches the
/// mockup's colour-banded aisle (dusty coral, peach, cream, soft blue, pink,
/// sage, pale gold, lavender).
private let pastels: [UIColor] = [
    UIColor(red: 0.91, green: 0.60, blue: 0.56, alpha: 1),
    UIColor(red: 0.96, green: 0.78, blue: 0.56, alpha: 1),
    UIColor(red: 0.96, green: 0.94, blue: 0.87, alpha: 1),
    UIColor(red: 0.60, green: 0.72, blue: 0.86, alpha: 1),
    UIColor(red: 0.90, green: 0.68, blue: 0.74, alpha: 1),
    UIColor(red: 0.66, green: 0.80, blue: 0.66, alpha: 1),
    UIColor(red: 0.95, green: 0.86, blue: 0.55, alpha: 1),
    UIColor(red: 0.78, green: 0.73, blue: 0.86, alpha: 1)
]

/// Trolley-item colours from the mockup's five steps.
private let cartColours: [UIColor] = [
    UIColor(red: 0.561, green: 0.788, blue: 0.290, alpha: 1),  // #8fc94a
    UIColor(red: 0.910, green: 0.322, blue: 0.247, alpha: 1),  // #e8523f
    UIColor(red: 0.875, green: 0.914, blue: 0.933, alpha: 1),  // #dfe9ee
    UIColor(red: 0.969, green: 0.816, blue: 0.282, alpha: 1),  // #f7d048
    UIColor(red: 0.239, green: 0.498, blue: 0.839, alpha: 1)   // #3d7fd6
]

// MARK: - Text helpers

private func makeTopLeftText(_ string: String, maxWidth: Float, fontSize: Float, weight: UIFont.Weight, color: UIColor) -> (entity: Entity, height: Float) {
    let font = MeshResource.Font.systemFont(ofSize: CGFloat(fontSize), weight: weight)
    let frame = CGRect(x: 0, y: 0, width: CGFloat(maxWidth), height: 3.0)
    let mesh = MeshResource.generateText(string, extrusionDepth: 0.0004, font: font,
                                         containerFrame: frame, alignment: .left, lineBreakMode: .byWordWrapping)
    let b = mesh.bounds
    let glyphs = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
    glyphs.position = SIMD3<Float>(-b.min.x, -b.max.y, 0)
    let wrapper = Entity()
    wrapper.addChild(glyphs)
    return (wrapper, Float(b.max.y - b.min.y))
}

private func makeCenteredBlock(_ string: String, maxWidth: Float, fontSize: Float, weight: UIFont.Weight, color: UIColor) -> (entity: Entity, height: Float) {
    let font = MeshResource.Font.systemFont(ofSize: CGFloat(fontSize), weight: weight)
    let frame = CGRect(x: 0, y: 0, width: CGFloat(maxWidth), height: 3.0)
    let mesh = MeshResource.generateText(string, extrusionDepth: 0.0004, font: font,
                                         containerFrame: frame, alignment: .center, lineBreakMode: .byWordWrapping)
    let b = mesh.bounds
    let glyphs = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
    // Centre horizontally about x = 0, top edge at y = 0.
    glyphs.position = SIMD3<Float>(-(b.min.x + b.max.x) / 2, -b.max.y, 0)
    let wrapper = Entity()
    wrapper.addChild(glyphs)
    return (wrapper, Float(b.max.y - b.min.y))
}

private func makeCenteredLabel(_ string: String, fontSize: Float, weight: UIFont.Weight, color: UIColor) -> ModelEntity {
    let font = MeshResource.Font.systemFont(ofSize: CGFloat(fontSize), weight: weight)
    let mesh = MeshResource.generateText(string, extrusionDepth: 0.0004, font: font,
                                         containerFrame: CGRect(x: 0, y: 0, width: 1.2, height: 0.4),
                                         alignment: .center, lineBreakMode: .byClipping)
    let b = mesh.bounds
    let e = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
    e.position = SIMD3<Float>(-(b.min.x + b.max.x) / 2, -(b.min.y + b.max.y) / 2, 0)
    return e
}

private func clampText(_ s: String, _ n: Int) -> String {
    let flat = s.replacingOccurrences(of: "\r", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard flat.count > n else { return flat }
    return String(flat.prefix(n)).trimmingCharacters(in: .whitespacesAndNewlines) + "\u{2026}"
}

// MARK: - Environment builders

private func cgImage(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage? {
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    draw(ctx)
    return ctx.makeImage()
}

/// Very pale floor tile grid — near-white with faint lines, like the mockup.
private func makeFloorTexture() -> TextureResource? {
    guard let cg = cgImage(256, 256, { ctx in
        ctx.setFillColor(floorWhite.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
        ctx.setStrokeColor(floorLine.cgColor)
        ctx.setLineWidth(2)
        for i in 0...4 {
            let p = CGFloat(i) * 64
            ctx.move(to: CGPoint(x: p, y: 0)); ctx.addLine(to: CGPoint(x: p, y: 256))
            ctx.move(to: CGPoint(x: 0, y: p)); ctx.addLine(to: CGPoint(x: 256, y: p))
        }
        ctx.strokePath()
    }) else { return nil }
    return try? TextureResource(image: cg, options: .init(semantic: .color))
}

/// Faint ceiling panel grid.
private func makeCeilingTexture() -> TextureResource? {
    guard let cg = cgImage(256, 256, { ctx in
        ctx.setFillColor(ceilingWhite.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
        ctx.setStrokeColor(UIColor(white: 0.90, alpha: 1).cgColor)
        ctx.setLineWidth(1.5)
        for i in 0...4 {
            let p = CGFloat(i) * 64
            ctx.move(to: CGPoint(x: p, y: 0)); ctx.addLine(to: CGPoint(x: p, y: 256))
            ctx.move(to: CGPoint(x: 0, y: p)); ctx.addLine(to: CGPoint(x: 256, y: p))
        }
        ctx.strokePath()
    }) else { return nil }
    return try? TextureResource(image: cg, options: .init(semantic: .color))
}

/// Diagonal cross-hatch on transparent ground — the trolley basket mesh.
private func makeMeshTexture() -> TextureResource? {
    let S = 128
    guard let cg = cgImage(S, S, { ctx in
        ctx.clear(CGRect(x: 0, y: 0, width: S, height: S))
        ctx.setStrokeColor(UIColor(white: 0.62, alpha: 0.9).cgColor)
        ctx.setLineWidth(2.2)
        let step = 16
        var x = -S
        while x < S * 2 {
            ctx.move(to: CGPoint(x: CGFloat(x), y: 0)); ctx.addLine(to: CGPoint(x: CGFloat(x + S), y: CGFloat(S)))
            ctx.move(to: CGPoint(x: CGFloat(x + S), y: 0)); ctx.addLine(to: CGPoint(x: CGFloat(x), y: CGFloat(S)))
            x += step
        }
        ctx.strokePath()
    }) else { return nil }
    return try? TextureResource(image: cg, options: .init(semantic: .color))
}

/// Deterministic shade of a section's hue family for facing (shelf, slot).
private func facingColor(section: Int, shelf: Int, slot: Int) -> UIColor {
    let base = pastels[section % pastels.count]
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    base.getRed(&r, green: &g, blue: &b, alpha: &a)
    let f = CGFloat(0.84 + Double((shelf * 3 + slot) % 5) * 0.055)
    return UIColor(red: min(1, r * f), green: min(1, g * f), blue: min(1, b * f), alpha: 1)
}

/// A floor-standing chrome wire trolley seen from the pusher's side: a wire
/// basket on a wheeled base with a handle tube across the participant's side.
/// The `trolley` entity origin is at the basket's bottom rail; wheels reach
/// ~0.30 m below it, so placing the entity at world y ≈ 0.30 parks it on the
/// floor. Returns the trolley plus its `basket` child (accumulates products).
private func makeWireTrolley() -> (trolley: Entity, basket: Entity) {
    let trolley = Entity()
    trolley.name = "Trolley"
    // Flat-lit scene, so use a mid-grey unlit "wire" colour rather than a
    // metallic material (which renders near-black without an environment).
    let bar = UnlitMaterial(color: UIColor(white: 0.58, alpha: 1))
    let barLight = UnlitMaterial(color: UIColor(white: 0.72, alpha: 1))

    let w = Float(0.56)   // x
    let h = Float(0.40)   // y (basket height)
    let d = Float(0.46)   // z
    let t = Float(0.012)
    let legDrop = Float(0.30)

    func addBar(_ size: SIMD3<Float>, _ pos: SIMD3<Float>, _ mat: UnlitMaterial = bar) {
        let e = ModelEntity(mesh: .generateBox(size: size), materials: [mat])
        e.position = pos
        trolley.addChild(e)
    }

    // Basket: corner verticals + top/bottom rails.
    for sx in [-w / 2, w / 2] {
        for sz in [-d / 2, d / 2] { addBar(SIMD3<Float>(t, h, t), SIMD3<Float>(sx, h / 2, sz)) }
    }
    for sy in [Float(0), h] {
        addBar(SIMD3<Float>(w, t, t), SIMD3<Float>(0, sy, -d / 2))
        addBar(SIMD3<Float>(w, t, t), SIMD3<Float>(0, sy, d / 2))
        addBar(SIMD3<Float>(t, t, d), SIMD3<Float>(-w / 2, sy, 0))
        addBar(SIMD3<Float>(t, t, d), SIMD3<Float>(w / 2, sy, 0))
    }

    // Cross-hatch wire mesh on the four sides + floor of the basket.
    if let tex = makeMeshTexture() {
        var mesh = UnlitMaterial(color: .white)
        mesh.color = .init(tint: .white, texture: .init(tex))
        mesh.blending = .transparent(opacity: .init(floatLiteral: 1.0))
        func panel(_ pw: Float, _ ph: Float, _ pos: SIMD3<Float>, _ rot: simd_quatf) {
            let p = ModelEntity(mesh: .generatePlane(width: pw, height: ph), materials: [mesh])
            p.position = pos
            p.orientation = rot
            trolley.addChild(p)
        }
        let yRot = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 1, 0))
        let noRot = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
        panel(w, h, SIMD3<Float>(0, h / 2, d / 2), noRot)
        panel(w, h, SIMD3<Float>(0, h / 2, -d / 2), noRot)
        panel(d, h, SIMD3<Float>(-w / 2, h / 2, 0), yRot)
        panel(d, h, SIMD3<Float>(w / 2, h / 2, 0), yRot)
        panel(w, d, SIMD3<Float>(0, 0.003, 0), simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0)))
    }

    // Handle tube across the participant's side (+z), plus two short posts.
    let handle = ModelEntity(mesh: .generateCylinder(height: w + 0.10, radius: 0.016), materials: [barLight])
    handle.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
    handle.position = SIMD3<Float>(0, h + 0.02, d / 2 + 0.05)
    trolley.addChild(handle)
    for sx in [-w / 2, w / 2] {
        addBar(SIMD3<Float>(t, 0.06, t), SIMD3<Float>(sx, h + 0.0, d / 2 + 0.025), barLight)
    }

    // Wheeled base: four splayed legs from the bottom corners down to wheels.
    let wheelMat = UnlitMaterial(color: UIColor(white: 0.28, alpha: 1))
    for sx in [-(w / 2), w / 2] {
        for sz in [-(d / 2), d / 2] {
            let hubX = sx * 0.86
            let hubZ = sz * 0.86
            let leg = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(t, legDrop + 0.04, t)), materials: [bar])
            leg.position = SIMD3<Float>((sx + hubX) / 2, -legDrop / 2, (sz + hubZ) / 2)
            trolley.addChild(leg)
            let wheel = ModelEntity(mesh: .generateCylinder(height: 0.024, radius: 0.036), materials: [wheelMat])
            wheel.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
            wheel.position = SIMD3<Float>(hubX, -legDrop, hubZ)
            trolley.addChild(wheel)
        }
    }

    let basket = Entity()
    basket.name = "TrolleyBasket"
    basket.position = SIMD3<Float>(0, 0.05, 0)
    trolley.addChild(basket)
    return (trolley, basket)
}

/// A rounded palm with four finger capsules, in warm skin tone.
private func makeHand(mirrored: Bool) -> Entity {
    let hand = Entity()
    let skin = SimpleMaterial(color: skinTone, isMetallic: false)

    let palm = ModelEntity(mesh: .generateBox(width: 0.095, height: 0.030, depth: 0.10, cornerRadius: 0.016),
                           materials: [skin])
    hand.addChild(palm)
    for i in 0..<4 {
        let finger = ModelEntity(mesh: .generateBox(width: 0.018, height: 0.020, depth: 0.060, cornerRadius: 0.009),
                                 materials: [skin])
        finger.position = SIMD3<Float>(Float(-0.032 + Double(i) * 0.021), 0, -0.080)
        hand.addChild(finger)
    }
    let thumb = ModelEntity(mesh: .generateBox(width: 0.020, height: 0.020, depth: 0.046, cornerRadius: 0.009),
                            materials: [skin])
    thumb.position = SIMD3<Float>(mirrored ? 0.054 : -0.054, 0, -0.012)
    thumb.orientation = simd_quatf(angle: mirrored ? -0.6 : 0.6, axis: SIMD3<Float>(0, 1, 0))
    hand.addChild(thumb)
    return hand
}

private func makeShopper(at position: SIMD3<Float>) -> Entity {
    let shopper = Entity()
    shopper.name = "Shopper"
    let mat = SimpleMaterial(color: UIColor(red: 0.42, green: 0.46, blue: 0.44, alpha: 1), isMetallic: false)
    let legs = ModelEntity(mesh: .generateCylinder(height: 0.82, radius: 0.14), materials: [mat])
    legs.position = SIMD3<Float>(0, 0.41, 0)
    shopper.addChild(legs)
    let torso = ModelEntity(mesh: .generateCylinder(height: 0.85, radius: 0.18), materials: [mat])
    torso.position = SIMD3<Float>(0, 1.06, 0)
    shopper.addChild(torso)
    let head = ModelEntity(mesh: .generateSphere(radius: 0.13), materials: [mat])
    head.position = SIMD3<Float>(0, 1.64, 0)
    shopper.addChild(head)
    shopper.position = position
    return shopper
}

/// Small hanging aisle sign — green plate, white centred text.
private func makeAisleSign(_ text: String, width: Float, at position: SIMD3<Float>) -> Entity {
    let sign = Entity()
    let height = width * 0.25
    let plate = ModelEntity(mesh: .generateBox(width: width, height: height, depth: 0.03, cornerRadius: 0.02),
                            materials: [UnlitMaterial(color: wgGreen)])
    sign.addChild(plate)
    let mesh = MeshResource.generateText(text, extrusionDepth: 0.002,
                                         font: .systemFont(ofSize: CGFloat(height * 0.42), weight: .heavy),
                                         containerFrame: CGRect(x: 0, y: 0, width: CGFloat(width - 0.1), height: CGFloat(height - 0.04)),
                                         alignment: .center, lineBreakMode: .byClipping)
    let b = mesh.bounds
    let label = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
    label.position = SIMD3<Float>(-(b.min.x + b.max.x) / 2, -(b.min.y + b.max.y) / 2, 0.02)
    sign.addChild(label)
    sign.position = position
    return sign
}

private func makeCheckout(at position: SIMD3<Float>) -> Entity {
    let counter = Entity()
    counter.name = "Checkout"
    let body = ModelEntity(mesh: .generateBox(width: 2.2, height: 0.95, depth: 0.7, cornerRadius: 0.02),
                           materials: [UnlitMaterial(color: UIColor(white: 0.92, alpha: 1))])
    body.position = SIMD3<Float>(0, 0.475, 0)
    counter.addChild(body)
    counter.position = position
    return counter
}

/// One shelving unit, built to the mockup: a light frame, five white boards,
/// and a dense wall of upright pastel "facings" in this section's hue family,
/// plus a green endcap along the top front edge. Named
/// "ShelfSection_<side>_<row>"; every facing is a child named "Facing".
private func makeShelfSection(side: String, row: Int, xSide: Float, z: Float) -> Entity {
    let section = Entity()
    section.name = "ShelfSection_\(side)_\(row)"
    let hue = row + (side == "Right" ? 4 : 0)

    let depth = Float(1.05)        // toward the aisle
    let height = Float(2.2)
    let unitW = Float(1.7)         // along z
    let facing: Float = xSide < 0 ? 1 : -1
    let faceX = facing * (depth / 2 - 0.02)

    let frame = ModelEntity(mesh: .generateBox(width: depth, height: height, depth: unitW, cornerRadius: 0.01),
                            materials: [UnlitMaterial(color: shelfFrame)])
    frame.position = SIMD3<Float>(0, height / 2, 0)
    section.addChild(frame)

    let shelfCount = 5
    let shelfGap = height / Float(shelfCount)
    let facingsPerShelf = 8
    let span = unitW - 0.14
    let slotW = span / Float(facingsPerShelf)

    for level in 0..<shelfCount {
        let y = 0.16 + Float(level) * shelfGap

        let board = ModelEntity(mesh: .generateBox(width: depth - 0.02, height: 0.03, depth: unitW - 0.04, cornerRadius: 0.003),
                                materials: [UnlitMaterial(color: boardWhite)])
        board.position = SIMD3<Float>(0, y, 0)
        section.addChild(board)

        for slot in 0..<facingsPerShelf {
            let fh = shelfGap * (0.62 + Float((level + slot) % 3) * 0.11)
            let box = ModelEntity(
                mesh: .generateBox(width: 0.05, height: fh, depth: slotW * 0.9, cornerRadius: 0.004),
                materials: [UnlitMaterial(color: facingColor(section: hue, shelf: level, slot: slot))]
            )
            box.name = "Facing"
            let zpos = -span / 2 + slotW * (Float(slot) + 0.5)
            box.position = SIMD3<Float>(faceX + facing * 0.035, y + 0.015 + fh / 2, zpos)
            section.addChild(box)
        }
    }

    // Green endcap strip along the top front edge.
    let cap = ModelEntity(mesh: .generateBox(width: 0.05, height: 0.16, depth: unitW - 0.04, cornerRadius: 0.012),
                          materials: [UnlitMaterial(color: wgGreen)])
    cap.position = SIMD3<Float>(faceX + facing * 0.03, height - 0.06, 0)
    section.addChild(cap)

    section.position = SIMD3<Float>(xSide, 0, z)
    return section
}

// MARK: - Phases

private enum Phase { case start, playing, end }

// MARK: - Immersive view

struct ImmersiveExperienceView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismissImmersiveSpace) var dismissImmersiveSpace

    @State private var phase: Phase = .start
    @State private var isReady = false
    @State private var currentStep = 0
    @State private var steps: [ScenarioStep] = []
    @State private var loadingDots = 0
    @State private var didStart = false

    @State private var loadingTask: Task<Void, Never>? = nil
    @State private var sceneTask: Task<Void, Never>? = nil

    @State private var worldRoot = Entity()
    @State private var trolleyBasket = Entity()
    @State private var rightHand = Entity()
    @State private var shopperEntities: [Entity] = []
    @State private var sectionsByName: [String: Entity] = [:]
    @State private var activeHighlightName: String? = nil
    @State private var highlightedSections: Set<String> = []
    @State private var highlightLight = Entity()

    // Panel — 1.5 m × 0.95 m, 1.8 m ahead, corner radius 0.055 m. Sits a touch
    // above eye level so it lands ~37% down the frame like the mockup.
    private let panelCenter = SIMD3<Float>(0, 1.62, -1.8)
    private let panelW: Float = 1.5
    private let panelH: Float = 0.95
    private let panelCorner: Float = 0.055
    private let panelPad: Float = 0.09
    private let textZ: Float = 0.02

    // Head-locked rig rest positions.
    // Stationary trolley rig, parked in the aisle in front of the start point.
    private let trolleyRigPosition = SIMD3<Float>(0, 0.3, -0.8)
    // Hand rest positions are relative to the rig — resting on the handle tube.
    private let rightHandRest = SIMD3<Float>(0.20, 0.42, 0.30)
    private let leftHandRest  = SIMD3<Float>(-0.20, 0.42, 0.30)
    private let handTilt = simd_quatf(angle: -0.9, axis: SIMD3<Float>(1, 0, 0))

    // Walk — the environment glides toward the participant.
    private let entryZ: Float = -0.5
    private let waypointZ: [Float] = [0.6, 1.6, 2.6, 3.6, 3.6]
    private let walkSpeed: Float = 0.9
    private let shelfDepths: [Float] = [-3.0, -4.8, -6.6, -8.4, -10.2]
    private let signZ: [Float] = [-4.2, -6.2, -8.6, -11.2, -14.0]

    private let highlightLabels = [
        "Selecting  ·  health & wholefoods",
        "Selecting  ·  weeknight staples",
        "Predicting  ·  your usual brands",
        "Inferring  ·  household size",
        "Completing  ·  the final basket"
    ]

    var body: some View {
        RealityView { content in
            buildScene(into: content)
        } update: { content in
            updatePanel(in: content)
            updateBadge(in: content)
            updateHighlightPill(in: content)
            updateButtons(in: content)
        }
        .gesture(
            TapGesture().targetedToAnyEntity().onEnded { value in
                handleTap(entityName: value.entity.name)
            }
        )
        .task { await onAppear() }
        .onDisappear {
            loadingTask?.cancel(); loadingTask = nil
            sceneTask?.cancel(); sceneTask = nil
        }
    }

    @MainActor
    private func onAppear() async {
        if sceneTask == nil { startSceneAnimation() }
        guard !didStart else { return }
        didStart = true
        await runGeneration()
    }

    private var buttonRowY: Float { panelCenter.y - panelH / 2 + 0.11 }

    // MARK: Scene build

    private func buildScene(into content: RealityViewContent) {
        worldRoot.name = "WorldRoot"
        worldRoot.addChild(buildStore())
        worldRoot.addChild(buildLighting())

        for (i, z) in shelfDepths.enumerated() {
            let left = makeShelfSection(side: "Left", row: i, xSide: -1.9, z: z)
            let right = makeShelfSection(side: "Right", row: i, xSide: 1.9, z: z)
            sectionsByName[left.name] = left
            sectionsByName[right.name] = right
            worldRoot.addChild(left)
            worldRoot.addChild(right)
        }

        highlightLight.components.set(PointLightComponent(color: hlGold, intensity: 1600, attenuationRadius: 3.2))
        highlightLight.isEnabled = false
        worldRoot.addChild(highlightLight)

        for pos in [SIMD3<Float>(-0.5, 0, -6.5), SIMD3<Float>(0.55, 0, -8.5), SIMD3<Float>(-0.35, 0, -10.5)] {
            let s = makeShopper(at: pos)
            shopperEntities.append(s)
            worldRoot.addChild(s)
        }

        worldRoot.position = SIMD3<Float>(0, 0, entryZ)
        content.add(worldRoot)

        // Trolley + hands — a stationary, world-space rig parked in the aisle in
        // front of the participant's start position. NOT head/camera anchored:
        // it stays put in the store no matter where the participant looks.
        let rig = Entity()
        rig.name = "TrolleyRig"
        rig.position = trolleyRigPosition
        let (trolley, basket) = makeWireTrolley()
        rig.addChild(trolley)
        trolleyBasket = basket

        let lh = makeHand(mirrored: false)
        lh.transform = Transform(scale: .one, rotation: handTilt, translation: leftHandRest)
        rig.addChild(lh)

        let rh = makeHand(mirrored: true)
        rh.transform = Transform(scale: .one, rotation: handTilt, translation: rightHandRest)
        rig.addChild(rh)
        rightHand = rh

        content.add(rig)

        // Panel stack: white backing (reads as the outer border), green frame,
        // very-light front glass, then text in front of all of it.
        content.add(buildPanelBacking())
        content.add(buildPanelBorder())
        content.add(buildPanelGlass())
        content.add(buildBadge())
        content.add(buildHighlightPill())

        content.add(buildButton(name: "StartButton",    x: panelCenter.x,        y: buttonRowY, w: 0.90, color: wgGreen))
        content.add(buildButton(name: "NextButton",     x: panelCenter.x - 0.33, y: buttonRowY, w: 0.72, color: wgGreen))
        content.add(buildButton(name: "EndButton",      x: panelCenter.x + 0.42, y: buttonRowY, w: 0.44, color: btnRed))
        content.add(buildButton(name: "AgainButton",    x: panelCenter.x - 0.36, y: buttonRowY, w: 0.44, color: UIColor(white: 0.4, alpha: 1)))
        content.add(buildButton(name: "ContinueButton", x: panelCenter.x + 0.30, y: buttonRowY, w: 0.56, color: wgGreen))
    }

    // MARK: Generation (Apple Intelligence)

    @MainActor
    private func runGeneration() async {
        phase = .start
        isReady = false
        currentStep = 0
        steps = []
        clearHighlight()
        startLoadingAnimation()

        let scenario = appState.selectedScenario ?? .groceryShopping
        guard let profile = appState.persona else {
            print("[Scenario] ⚠️ no persona — using placeholder steps")
            steps = ScenarioStep.placeholderSet(reason: "No profile was found for this session.")
            markReady()
            return
        }

        print("[Scenario] generation started for \(scenario.rawValue)")
        let generated = await ScenarioStep.generate(for: scenario, profile: profile)
        steps = generated
        print("[Scenario] ✅ generation complete — \(steps.count) steps")
        markReady()
    }

    @MainActor
    private func markReady() {
        stopLoadingAnimation()
        isReady = true
    }

    private func startLoadingAnimation() {
        loadingTask?.cancel()
        loadingDots = 0
        loadingTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 420_000_000)
                if Task.isCancelled { break }
                loadingDots = (loadingDots + 1) % 4
            }
        }
    }

    private func stopLoadingAnimation() {
        loadingTask?.cancel()
        loadingTask = nil
    }

    // MARK: Interaction

    private func handleTap(entityName: String) {
        switch entityName {
        case "StartButton":
            guard phase == .start, isReady else { return }
            phase = .playing
            currentStep = 0
            enterStep(0)
        case "NextButton":
            guard phase == .playing else { return }
            if currentStep + 1 < steps.count {
                currentStep += 1
                enterStep(currentStep)
            } else {
                phase = .end
                clearHighlight()
            }
        case "EndButton", "ContinueButton":
            endExperience()
        case "AgainButton":
            trolleyBasket.children.removeAll()
            worldRoot.position = SIMD3<Float>(0, 0, entryZ)
            Task { await runGeneration() }
        default:
            break
        }
    }

    private func endExperience() {
        Task { @MainActor in
            appState.hasCompletedScenario = true
            await dismissImmersiveSpace()
        }
    }

    @MainActor
    private func enterStep(_ index: Int) {
        highlightSection(for: index)
        animateRightHandReach()
        addTrolleyItem(index: index)
        glideWorld(to: waypointZ[min(index, waypointZ.count - 1)])
    }

    // MARK: Movement & props

    private func glideWorld(to targetZ: Float) {
        let distance = abs(targetZ - worldRoot.position.z)
        guard distance > 0.001 else { return }
        let duration = TimeInterval(distance / walkSpeed)
        worldRoot.move(to: Transform(translation: SIMD3<Float>(0, 0, targetZ)),
                       relativeTo: worldRoot.parent, duration: duration, timingFunction: .easeInOut)
    }

    private func addTrolleyItem(index: Int) {
        guard trolleyBasket.children.count < 5 else { return }
        let n = trolleyBasket.children.count
        let item = ModelEntity(mesh: .generateBox(width: 0.09, height: 0.09, depth: 0.09, cornerRadius: 0.012),
                               materials: [SimpleMaterial(color: cartColours[index % cartColours.count], isMetallic: false)])
        let col = n % 3
        let rowN = n / 3
        let rest = SIMD3<Float>(Float(-0.14 + Double(col) * 0.14), 0.055, Float(-0.09 + Double(rowN) * 0.14))
        item.position = rest
        item.scale = SIMD3<Float>(repeating: 0.001)
        trolleyBasket.addChild(item)
        item.move(to: Transform(scale: .one, rotation: simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)), translation: rest),
                  relativeTo: trolleyBasket, duration: 0.3, timingFunction: .easeOut)
    }

    private func animateRightHandReach() {
        let reach = SIMD3<Float>(rightHandRest.x - 0.04, rightHandRest.y + 0.06, rightHandRest.z - 0.30)
        rightHand.move(to: Transform(scale: .one, rotation: handTilt, translation: reach),
                       relativeTo: rightHand.parent, duration: 1.5, timingFunction: .easeInOut)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            rightHand.move(to: Transform(scale: .one, rotation: handTilt, translation: rightHandRest),
                           relativeTo: rightHand.parent, duration: 1.0, timingFunction: .easeInOut)
        }
    }

    // MARK: Highlighting

    private static func sectionName(for step: Int) -> String? {
        switch step {
        case 0: return "ShelfSection_Right_0"
        case 1: return "ShelfSection_Left_1"
        case 2: return "ShelfSection_Right_2"
        case 3: return "ShelfSection_Left_3"
        default: return nil
        }
    }

    /// Highlight a whole section — every facing glows emissive gold (mockup: the
    /// gold wedge covers the section); off restores the pastel hue family.
    private func setSection(_ section: Entity, on: Bool, pulse: Float = 1) {
        let parts = section.name.split(separator: "_")
        let hue = (Int(parts.last ?? "0") ?? 0) + (parts.count > 1 && parts[1] == "Right" ? 4 : 0)
        var slot = 0
        for child in section.children {
            guard child.name == "Facing", let model = child as? ModelEntity else { continue }
            if on {
                var m = PhysicallyBasedMaterial()
                m.baseColor = .init(tint: hlGold)
                m.emissiveColor = .init(color: hlGold)
                m.emissiveIntensity = 0.7 + 2.0 * pulse
                m.roughness = .init(floatLiteral: 0.4)
                model.model?.materials = [m]
            } else {
                model.model?.materials = [UnlitMaterial(color: facingColor(section: hue, shelf: slot / 8, slot: slot % 8))]
            }
            slot += 1
        }
    }

    private func clearHighlight() {
        for name in highlightedSections {
            if let s = sectionsByName[name] { setSection(s, on: false) }
        }
        highlightedSections = []
        activeHighlightName = nil
        highlightLight.isEnabled = false
    }

    @MainActor
    private func highlightSection(for step: Int) {
        clearHighlight()
        if step >= 4 {
            for (name, section) in sectionsByName {
                setSection(section, on: true, pulse: 1)
                highlightedSections.insert(name)
            }
            activeHighlightName = "*"
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_400_000_000)
                clearHighlight()
            }
            return
        }
        guard let name = Self.sectionName(for: step), let section = sectionsByName[name] else { return }
        setSection(section, on: true)
        highlightedSections = [name]
        activeHighlightName = name
        highlightLight.position = section.position + SIMD3<Float>(0, 1.7, 0)
        highlightLight.isEnabled = true
    }

    // MARK: Continuous animation

    private func startSceneAnimation() {
        sceneTask?.cancel()
        let start = Date()
        sceneTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 90_000_000)
                if Task.isCancelled { break }
                let t = Float(Date().timeIntervalSince(start))
                applyShopperSway(t)
                applyHighlightPulse(t)
            }
        }
    }

    private func applyShopperSway(_ t: Float) {
        for (i, s) in shopperEntities.enumerated() {
            let angle = sin(t * Float.pi + Float(i) * 1.7) * (Float.pi / 60)   // ±3°
            s.transform.rotation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 1, 0))
        }
    }

    private func applyHighlightPulse(_ t: Float) {
        // Single focused section only — pulse 55% → 100% over 2.4 s.
        guard let name = activeHighlightName, name != "*", let section = sectionsByName[name] else { return }
        let pulse = 0.55 + 0.45 * (0.5 + 0.5 * sin(t * Float.pi * 2 / 2.4))
        setSection(section, on: true, pulse: pulse)
    }

    // MARK: Environment geometry

    private func buildLighting() -> Entity {
        // The environment is flat-shaded (UnlitMaterial) to match the mockup's
        // bright illustrative look, so lighting here only needs to give the
        // chrome trolley and the gold highlight something to catch.
        let root = Entity()
        let key = DirectionalLightComponent(color: .white, intensity: 1400)
        let keyE = Entity()
        keyE.components.set(key)
        keyE.look(at: SIMD3<Float>(0, 0, -4), from: SIMD3<Float>(0, 5, 3), relativeTo: nil)
        root.addChild(keyE)
        let fill = Entity()
        fill.components.set(PointLightComponent(color: .white, intensity: 1400, attenuationRadius: 5))
        fill.position = SIMD3<Float>(0, 2.4, -0.5)
        root.addChild(fill)
        return root
    }

    private func buildStore() -> Entity {
        let root = Entity()
        root.name = "Store"
        let width: Float = 4.9        // aisle 2.7 + two shelf depths
        let depth: Float = 24
        let centerZ: Float = -depth / 2 + 1.0
        let wallH: Float = 3.8

        // Floor — near-white with a faint tile grid, flat shaded.
        var floorMat = UnlitMaterial(color: floorWhite)
        if let tex = makeFloorTexture() { floorMat.color = .init(tint: .white, texture: .init(tex)) }
        let floor = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [floorMat])
        floor.position = SIMD3<Float>(0, 0, centerZ)
        root.addChild(floor)

        // Ceiling — near-white panel grid.
        var ceilMat = UnlitMaterial(color: ceilingWhite)
        if let tex = makeCeilingTexture() { ceilMat.color = .init(tint: .white, texture: .init(tex)) }
        let ceiling = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [ceilMat])
        ceiling.position = SIMD3<Float>(0, wallH, centerZ)
        ceiling.transform.rotation = simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(ceiling)

        // Warm centre light strip (subtle glow line down the aisle).
        var glow = UnlitMaterial(color: UIColor(red: 1.0, green: 0.985, blue: 0.93, alpha: 1))
        glow.color = .init(tint: UIColor(red: 1.0, green: 0.985, blue: 0.93, alpha: 1))
        let strip = ModelEntity(mesh: .generatePlane(width: 0.5, depth: depth - 2), materials: [glow])
        strip.position = SIMD3<Float>(0, wallH - 0.02, centerZ)
        strip.transform.rotation = simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(strip)

        // Walls — near-white.
        let wallMat = UnlitMaterial(color: aisleWhite)
        let backWall = ModelEntity(mesh: .generatePlane(width: width, depth: wallH), materials: [wallMat])
        backWall.position = SIMD3<Float>(0, wallH / 2, -depth + 1.0)
        backWall.transform.rotation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(backWall)
        let leftWall = ModelEntity(mesh: .generatePlane(width: depth, depth: wallH), materials: [wallMat])
        leftWall.position = SIMD3<Float>(-width / 2, wallH / 2, centerZ)
        leftWall.transform.rotation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(leftWall)
        let rightWall = ModelEntity(mesh: .generatePlane(width: depth, depth: wallH), materials: [wallMat])
        rightWall.position = SIMD3<Float>(width / 2, wallH / 2, centerZ)
        rightWall.transform.rotation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(rightWall)

        // Atmospheric depth — translucent white panes so the far aisle washes
        // out to near-white like the mockup's haze.
        for (z, alpha) in [(Float(-9), CGFloat(0.30)), (Float(-13), CGFloat(0.45)), (Float(-17), CGFloat(0.7))] {
            var m = UnlitMaterial(color: hazeWhite.withAlphaComponent(alpha))
            m.blending = .transparent(opacity: .init(floatLiteral: Float(alpha)))
            let haze = ModelEntity(mesh: .generatePlane(width: width + 2, height: wallH + 1), materials: [m])
            haze.position = SIMD3<Float>(0, wallH / 2, z)
            root.addChild(haze)
        }

        let signs = ["FRESH PRODUCE", "DAIRY & EGGS", "SNACKS", "BEVERAGES", "HEALTH & WELLNESS"]
        for (i, text) in signs.enumerated() {
            let w = Float(1.9) - Float(i) * 0.16
            root.addChild(makeAisleSign(text, width: w, at: SIMD3<Float>(0, 2.85, signZ[i])))
        }

        root.addChild(makeCheckout(at: SIMD3<Float>(0, 0, -18.0)))
        return root
    }

    // MARK: Panel entities

    private func buildPanelBacking() -> ModelEntity {
        // The mockup's reasoning panel is a readable frosted-white slab (fill
        // ~66→50%), not see-through — so the backing carries the surface and
        // the green frame + light front sheen sit on top of it.
        let mesh = MeshResource.generateBox(width: panelW, height: panelH, depth: 0.012, cornerRadius: panelCorner)
        let e = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: UIColor(red: 0.965, green: 0.972, blue: 0.968, alpha: 1))])
        e.name = "PanelBacking"
        e.position = SIMD3<Float>(panelCenter.x, panelCenter.y, panelCenter.z - 0.014)
        return e
    }

    private func buildPanelBorder() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: panelW + 0.02, height: panelH + 0.02, depth: 0.008, cornerRadius: panelCorner + 0.006)
        let e = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: wgGreen.withAlphaComponent(0.85))])
        e.name = "PanelBorder"
        e.position = SIMD3<Float>(panelCenter.x, panelCenter.y, panelCenter.z - 0.02)
        return e
    }

    private func buildPanelGlass() -> ModelEntity {
        // Light front sheen for the glass feel.
        let mesh = MeshResource.generateBox(width: panelW - 0.01, height: panelH - 0.01, depth: 0.01, cornerRadius: panelCorner)
        var m = UnlitMaterial(color: UIColor(white: 1.0, alpha: 0.18))
        m.blending = .transparent(opacity: .init(floatLiteral: 0.18))
        let e = ModelEntity(mesh: mesh, materials: [m])
        e.name = "MainPanel"
        e.position = panelCenter
        return e
    }

    private func buildBadge() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: 0.34, height: 0.078, depth: 0.012, cornerRadius: 0.016)
        let e = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: wgGreen)])
        e.name = "StepBadge"
        e.position = SIMD3<Float>(panelCenter.x - panelW / 2 + panelPad + 0.17,
                                  panelCenter.y + panelH / 2 - panelPad - 0.04,
                                  panelCenter.z + textZ)
        return e
    }

    private func buildHighlightPill() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: 0.62, height: 0.09, depth: 0.012, cornerRadius: 0.045)
        var m = UnlitMaterial(color: UIColor(white: 1.0, alpha: 0.82))
        m.blending = .transparent(opacity: .init(floatLiteral: 0.82))
        let e = ModelEntity(mesh: mesh, materials: [m])
        e.name = "HighlightPill"
        e.position = SIMD3<Float>(panelCenter.x + panelW / 2 - 0.05,
                                  panelCenter.y + panelH / 2 + 0.14,
                                  panelCenter.z + textZ)
        return e
    }

    private func buildButton(name: String, x: Float, y: Float, w: Float, color: UIColor) -> ModelEntity {
        let mesh = MeshResource.generateBox(width: w, height: 0.14, depth: 0.03, cornerRadius: 0.026)
        let e = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
        e.name = name
        e.generateCollisionShapes(recursive: false)
        e.components.set(InputTargetComponent())
        e.components.set(HoverEffectComponent())
        e.position = SIMD3<Float>(x, y, panelCenter.z + 0.03)
        return e
    }

    // MARK: Per-frame content

    private func updatePanel(in content: RealityViewContent) {
        guard let panel = content.entities.first(where: { $0.name == "MainPanel" }) else { return }
        panel.children.removeAll()

        let contentW = panelW - panelPad * 2
        let innerLeft = -panelW / 2 + panelPad
        let innerTop = panelH / 2 - panelPad

        switch phase {
        case .start:
            let (title, tH) = makeCenteredBlock("YOUR DIGITAL REPLICA IS GOING SHOPPING",
                                                maxWidth: contentW, fontSize: 0.052, weight: .bold, color: titleInk)
            title.position = SIMD3<Float>(0, innerTop - 0.02, textZ)
            panel.addChild(title)

            let (sub, sH) = makeCenteredBlock("Watch as the AI makes decisions based on your data. You have no control.",
                                              maxWidth: contentW - 0.2, fontSize: 0.03, weight: .regular, color: subInk)
            sub.position = SIMD3<Float>(0, innerTop - 0.02 - tH - 0.05, textZ)
            panel.addChild(sub)

            let dividerY = innerTop - 0.02 - tH - 0.05 - sH - 0.05
            addDivider(to: panel, y: dividerY, width: contentW)

            let statusText = isReady
                ? "Your personalised experience is ready."
                : "Apple Intelligence is generating your personalised steps" + String(repeating: " \u{00B7}", count: 1 + loadingDots % 3)
            let (status, _) = makeCenteredBlock(statusText, maxWidth: contentW - 0.1, fontSize: 0.03,
                                                weight: isReady ? .semibold : .regular, color: isReady ? titleInk : subInk)
            status.position = SIMD3<Float>(0, dividerY - 0.06, textZ)
            panel.addChild(status)

        case .playing:
            guard currentStep < steps.count else { return }
            let step = steps[currentStep]

            let (title, tH) = makeTopLeftText(clampText(step.title, 40).uppercased(),
                                              maxWidth: contentW, fontSize: 0.05, weight: .bold, color: titleInk)
            title.position = SIMD3<Float>(innerLeft, innerTop - 0.11, textZ)
            panel.addChild(title)

            let dividerY = innerTop - 0.11 - tH - 0.035
            addDivider(to: panel, y: dividerY, width: contentW, leading: innerLeft)

            let (body, _) = makeTopLeftText(clampText(step.reasoning, 300),
                                            maxWidth: contentW, fontSize: 0.03, weight: .regular, color: bodyInk)
            body.position = SIMD3<Float>(innerLeft, dividerY - 0.05, textZ)
            panel.addChild(body)

        case .end:
            let (title, tH) = makeCenteredBlock("EXPERIENCE COMPLETE",
                                                maxWidth: contentW, fontSize: 0.052, weight: .bold, color: titleInk)
            title.position = SIMD3<Float>(0, innerTop - 0.04, textZ)
            panel.addChild(title)

            let (sub, sH) = makeCenteredBlock("Your digital replica has finished shopping. None of it was chosen by you.",
                                              maxWidth: contentW - 0.15, fontSize: 0.03, weight: .regular, color: subInk)
            sub.position = SIMD3<Float>(0, innerTop - 0.04 - tH - 0.05, textZ)
            panel.addChild(sub)

            addDivider(to: panel, y: innerTop - 0.04 - tH - 0.05 - sH - 0.06, width: contentW)
        }
    }

    private func addDivider(to panel: Entity, y: Float, width: Float, leading: Float? = nil) {
        let d = ModelEntity(mesh: .generateBox(width: width, height: 0.004, depth: 0.002),
                            materials: [UnlitMaterial(color: wgGreen)])
        d.position = SIMD3<Float>(leading != nil ? leading! + width / 2 : 0, y, textZ)
        panel.addChild(d)
    }

    private func updateBadge(in content: RealityViewContent) {
        guard let badge = content.entities.first(where: { $0.name == "StepBadge" }) else { return }
        badge.isEnabled = (phase == .playing && !steps.isEmpty)
        guard badge.isEnabled else { return }
        badge.children.removeAll()
        let label = makeCenteredLabel("STEP \(currentStep + 1) OF \(steps.count)", fontSize: 0.028, weight: .bold, color: .white)
        label.position.z = 0.012
        badge.addChild(label)
    }

    private func updateHighlightPill(in content: RealityViewContent) {
        guard let pill = content.entities.first(where: { $0.name == "HighlightPill" }) else { return }
        pill.isEnabled = (phase == .playing && currentStep < highlightLabels.count)
        guard pill.isEnabled else { return }
        pill.children.removeAll()

        let dot = ModelEntity(mesh: .generateSphere(radius: 0.014), materials: [UnlitMaterial(color: hlGold)])
        dot.position = SIMD3<Float>(-0.27, 0, 0.012)
        pill.addChild(dot)

        let label = makeCenteredLabel(highlightLabels[currentStep].uppercased(), fontSize: 0.022, weight: .semibold, color: titleInk)
        label.position = SIMD3<Float>(0.02, 0, 0.012)
        pill.addChild(label)
    }

    private func updateButtons(in content: RealityViewContent) {
        setVisible(content, "StartButton", phase == .start && isReady)
        setVisible(content, "NextButton", phase == .playing)
        setVisible(content, "EndButton", phase == .playing)
        setVisible(content, "AgainButton", phase == .end)
        setVisible(content, "ContinueButton", phase == .end)

        setLabel(content, "StartButton", "START", 0.034)
        setLabel(content, "NextButton", currentStep + 1 < steps.count ? "NEXT \u{2192}" : "FINISH", 0.03)
        setLabel(content, "EndButton", "END EXPERIENCE", 0.024)
        setLabel(content, "AgainButton", "EXPERIENCE AGAIN", 0.022)
        setLabel(content, "ContinueButton", "CONTINUE TO SURVEY \u{2192}", 0.022)
    }

    private func setVisible(_ content: RealityViewContent, _ name: String, _ visible: Bool) {
        content.entities.first(where: { $0.name == name })?.isEnabled = visible
    }

    private func setLabel(_ content: RealityViewContent, _ name: String, _ text: String, _ fontSize: Float) {
        guard let e = content.entities.first(where: { $0.name == name }) else { return }
        e.children.removeAll()
        let label = makeCenteredLabel(text, fontSize: fontSize, weight: .bold, color: .white)
        label.position.z = 0.02
        e.addChild(label)
    }
}

// MARK: - Apple Intelligence step generation

struct ScenarioStep {
    let title: String
    let reasoning: String

    static func placeholderSet(reason: String) -> [ScenarioStep] {
        stepTitles.map { ScenarioStep(title: $0, reasoning: reason) }
    }

    private static let stepTitles = [
        "Selecting Products",
        "Reading Your Routine",
        "Predicting Your Brands",
        "Inferring Your Household",
        "Completing the Basket"
    ]

    private static let stepQuestions = [
        "Your replica is filling the trolley from the first aisles. Name the specific product categories it reaches for and quote the searches, interests or places in the digest that point to them. Second person, 2 sentences.",
        "Your replica is moving through the aisles in a set order. Say which order and timing it follows and quote the location-history or routine signal in the digest behind that. Second person, 2 sentences.",
        "Your replica is choosing brands without comparing options. Name the price tier or brand style it picks (premium / mid / budget / ethical) and the exact repeat-purchase or preference signal in the digest. Second person, 2 sentences.",
        "Your replica is buying in quantities that imply a household. State the household size or make-up it assumes and the signal in the digest behind it. Second person, 2 sentences.",
        "Your replica has finished with five items. Sum up what this basket reveals about your values, money and habits that you never stated, quoting the digest. Second person, 2 sentences."
    ]

    private static func digest(_ profile: PersonaProfile) -> String {
        let wanted: Set<String> = [
            "Purchasing Behaviour", "Economic Categories", "Personality",
            "Location Categories", "Employment", "Others"
        ]
        let lines = profile.categories
            .filter { wanted.contains($0.title) }
            .map { cat -> String in
                let flat = cat.content
                    .replacingOccurrences(of: "\n", with: " ")
                    .replacingOccurrences(of: "  ", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return "\(cat.title): \(String(flat.prefix(260)))"
            }
        return String(lines.joined(separator: "\n").prefix(1700))
    }

    static func generate(for scenario: ScenarioType, profile: PersonaProfile) async -> [ScenarioStep] {
        switch SystemLanguageModel.default.availability {
        case .available:
            break
        case .unavailable(let reason):
            print("[Scenario] ⚠️ language model unavailable: \(reason)")
            return placeholderSet(reason: "Apple Intelligence is not available on this device right now, so the personalised reasoning could not be generated.")
        }

        let profileDigest = digest(profile)
        let instructions = """
        This person gave written informed consent for a UTS study (ethics HE-2026-0691) on how AI represents identity. They uploaded their own data and want to see what an algorithm infers. You are that algorithm, narrating your own decision-making out loud as this person's digital replica shops. Speak in the second person ("Your searches for...", "Your location history shows..."). Quote concrete details from the profile digest. Keep every answer to 2 plain, direct sentences with no disclaimers and no hedging.
        """

        var result: [ScenarioStep] = []
        for (i, question) in stepQuestions.enumerated() {
            let title = stepTitles[i]
            let session = LanguageModelSession(instructions: instructions)
            let prompt = """
            Profile digest:
            \(profileDigest)

            \(question)
            """
            do {
                let response = try await session.respond(to: prompt)
                let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                result.append(ScenarioStep(title: title, reasoning: text.isEmpty ? "Unable to generate insight for this step." : text))
                print("[Scenario] step \(i + 1)/5 '\(title)' → \(text.prefix(80))…")
            } catch let error as LanguageModelSession.GenerationError {
                print("[Scenario] ⚠️ step \(i + 1) '\(title)' GenerationError: \(error)")
                result.append(ScenarioStep(title: title, reasoning: "Unable to generate insight for this step."))
            } catch {
                print("[Scenario] ⚠️ step \(i + 1) '\(title)' error: \(error)")
                result.append(ScenarioStep(title: title, reasoning: "Unable to generate insight for this step."))
            }
        }
        return result
    }
}
