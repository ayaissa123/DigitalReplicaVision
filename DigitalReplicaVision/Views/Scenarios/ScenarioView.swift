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
private let wgGreenDark  = UIColor(red: 0.0,   green: 0.443, blue: 0.247, alpha: 1.0)   // #00713f
private let btnRed       = UIColor(red: 0.812, green: 0.278, blue: 0.216, alpha: 1.0)   // #cf4737
private let ambientGrey  = UIColor(red: 0.914, green: 0.937, blue: 0.929, alpha: 1.0)   // #e9efed
private let shelfGrey    = UIColor(red: 0.875, green: 0.894, blue: 0.878, alpha: 1.0)   // #dfe4e0
private let shelfEdge    = UIColor(red: 0.725, green: 0.761, blue: 0.737, alpha: 1.0)   // #b9c2bc
private let floorLight   = UIColor(red: 0.973, green: 0.976, blue: 0.969, alpha: 1.0)   // #f8f9f7
private let floorMid     = UIColor(red: 0.941, green: 0.949, blue: 0.933, alpha: 1.0)   // #f0f2ee
private let boardWhite   = UIColor(red: 0.97,  green: 0.97,  blue: 0.97,  alpha: 1.0)
private let hlGold       = UIColor(red: 0.957, green: 0.769, blue: 0.188, alpha: 1.0)   // #F4C430
private let titleInk     = UIColor(red: 0.102, green: 0.102, blue: 0.102, alpha: 1.0)   // #1A1A1A
private let bodyInk      = UIColor(red: 0.176, green: 0.176, blue: 0.176, alpha: 1.0)   // #2D2D2D
private let subInk       = UIColor(red: 0.353, green: 0.373, blue: 0.361, alpha: 1.0)   // #5A5F5C
private let chrome       = UIColor(red: 0.76,  green: 0.80,  blue: 0.83,  alpha: 1.0)
private let skinTone     = UIColor(red: 0.87,  green: 0.72,  blue: 0.60,  alpha: 1.0)

/// Varied product colours; no yellow/white so the gold highlight reads clearly.
private let productPalette: [UIColor] = [
    .systemRed, .systemOrange, .systemGreen, .systemTeal,
    .systemBlue, .systemIndigo, .systemPurple, .systemPink,
    .systemBrown, .systemCyan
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

private func makeTiledTexture(columns: Int, rows: Int, light: UIColor, dark: UIColor, grout: UIColor) -> TextureResource? {
    let cell = 24
    let width = max(columns, 1) * cell
    let height = max(rows, 1) * cell
    guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    for row in 0..<rows {
        for col in 0..<columns {
            ctx.setFillColor(((row + col) % 2 == 0 ? light : dark).cgColor)
            ctx.fill(CGRect(x: col * cell, y: row * cell, width: cell, height: cell))
        }
    }
    ctx.setStrokeColor(grout.cgColor)
    ctx.setLineWidth(1.5)
    for col in 0...columns {
        let x = CGFloat(col * cell)
        ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: CGFloat(height)))
    }
    for row in 0...rows {
        let y = CGFloat(row * cell)
        ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: CGFloat(width), y: y))
    }
    ctx.strokePath()
    guard let cg = ctx.makeImage() else { return nil }
    return try? TextureResource(image: cg, options: .init(semantic: .color))
}

/// Wire-frame chrome trolley — thin bars forming the basket, a push handle on
/// the participant's side, four wheels. Returns the trolley plus its `basket`.
private func makeWireTrolley() -> (trolley: Entity, basket: Entity) {
    let trolley = Entity()
    trolley.name = "Trolley"
    let bar = SimpleMaterial(color: chrome, isMetallic: true)

    let w = Float(0.52)   // x
    let h = Float(0.32)   // y
    let d = Float(0.40)   // z
    let t = Float(0.012)

    func addBar(_ size: SIMD3<Float>, _ pos: SIMD3<Float>) {
        let e = ModelEntity(mesh: .generateBox(size: size), materials: [bar])
        e.position = pos
        trolley.addChild(e)
    }
    for sx in [-w / 2, w / 2] {
        for sz in [-d / 2, d / 2] { addBar(SIMD3<Float>(t, h, t), SIMD3<Float>(sx, h / 2, sz)) }
    }
    for sy in [Float(0), h] {
        addBar(SIMD3<Float>(w, t, t), SIMD3<Float>(0, sy, -d / 2))
        addBar(SIMD3<Float>(w, t, t), SIMD3<Float>(0, sy, d / 2))
        addBar(SIMD3<Float>(t, t, d), SIMD3<Float>(-w / 2, sy, 0))
        addBar(SIMD3<Float>(t, t, d), SIMD3<Float>(w / 2, sy, 0))
    }
    // A few vertical mesh bars on the front face for the wire look.
    for i in 1..<5 {
        let x = -w / 2 + w * Float(i) / 5
        addBar(SIMD3<Float>(t * 0.7, h, t * 0.7), SIMD3<Float>(x, h / 2, d / 2))
    }

    let handle = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(w + 0.06, t * 1.8, t * 1.8)), materials: [bar])
    handle.position = SIMD3<Float>(0, h + 0.03, d / 2 + 0.06)
    trolley.addChild(handle)
    for sx in [-w / 2, w / 2] {
        let post = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(t, 0.09, t)), materials: [bar])
        post.position = SIMD3<Float>(sx, h + 0.015, d / 2 + 0.03)
        trolley.addChild(post)
    }

    let wheelMat = SimpleMaterial(color: UIColor(white: 0.2, alpha: 1), isMetallic: false)
    for sx in [-(w / 2 - 0.05), (w / 2 - 0.05)] {
        for sz in [-(d / 2 - 0.05), (d / 2 - 0.05)] {
            let wheel = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.032), materials: [wheelMat])
            wheel.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
            wheel.position = SIMD3<Float>(sx, -0.032, sz)
            trolley.addChild(wheel)
        }
    }

    let basket = Entity()
    basket.name = "TrolleyBasket"
    basket.position = SIMD3<Float>(0, 0.04, 0)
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
                           materials: [SimpleMaterial(color: shelfGrey, isMetallic: false)])
    body.position = SIMD3<Float>(0, 0.475, 0)
    counter.addChild(body)
    let belt = ModelEntity(mesh: .generateBox(width: 1.4, height: 0.05, depth: 0.5),
                           materials: [SimpleMaterial(color: UIColor(white: 0.35, alpha: 1), isMetallic: false)])
    belt.position = SIMD3<Float>(-0.3, 0.98, 0)
    counter.addChild(belt)
    counter.position = position
    return counter
}

/// One shelving unit — light frame, 5 boards + price rails, 4 varied products
/// per level. Named "ShelfSection_<side>_<row>"; products are "Product_<idx>".
private func makeShelfSection(side: String, row: Int, xSide: Float, z: Float) -> Entity {
    let section = Entity()
    section.name = "ShelfSection_\(side)_\(row)"

    let frameDepth = Float(1.1)     // toward the aisle
    let frameHeight = Float(2.2)
    let unitWidth = Float(1.7)      // along z
    let facing: Float = xSide < 0 ? 1 : -1
    let boardX = facing * (frameDepth / 2 - 0.03)

    let frame = ModelEntity(mesh: .generateBox(width: frameDepth, height: frameHeight, depth: unitWidth - 0.03, cornerRadius: 0.015),
                            materials: [SimpleMaterial(color: shelfGrey, isMetallic: false)])
    frame.position = SIMD3<Float>(0, frameHeight / 2, 0)
    section.addChild(frame)

    let edge = ModelEntity(mesh: .generateBox(width: 0.02, height: frameHeight, depth: unitWidth - 0.03),
                           materials: [SimpleMaterial(color: shelfEdge, isMetallic: false)])
    edge.position = SIMD3<Float>(boardX + facing * 0.02, frameHeight / 2, 0)
    section.addChild(edge)

    let levelSpacing = frameHeight / 5
    let productsPerLevel = 4
    let span = unitWidth - 0.24
    let stepZ = span / Float(productsPerLevel)

    for level in 0..<5 {
        let boardY = 0.22 + Float(level) * levelSpacing
        let board = ModelEntity(mesh: .generateBox(width: frameDepth - 0.05, height: 0.022, depth: unitWidth - 0.06, cornerRadius: 0.004),
                                materials: [SimpleMaterial(color: boardWhite, isMetallic: false)])
        board.position = SIMD3<Float>(0, boardY, 0)
        section.addChild(board)

        let rail = ModelEntity(mesh: .generateBox(width: 0.008, height: 0.036, depth: unitWidth - 0.12, cornerRadius: 0.003),
                               materials: [SimpleMaterial(color: .white, isMetallic: false)])
        rail.position = SIMD3<Float>(boardX + facing * 0.03, boardY - 0.028, 0)
        section.addChild(rail)

        for slot in 0..<productsPerLevel {
            let shape = (level + slot) % 3
            let colorIndex = (row * 7 + level * 3 + slot * 2) % productPalette.count
            let mesh: MeshResource
            let ph: Float
            let clearance: Float
            switch shape {
            case 0: ph = 0.16; clearance = 0.06; mesh = .generateBox(width: 0.11, height: ph, depth: 0.08, cornerRadius: 0.006)
            case 1: ph = 0.22; clearance = 0.034; mesh = .generateCylinder(height: ph, radius: 0.034)
            default: ph = 0.12; clearance = 0.048; mesh = .generateCylinder(height: ph, radius: 0.048)
            }
            let product = ModelEntity(mesh: mesh, materials: [SimpleMaterial(color: productPalette[colorIndex], isMetallic: false)])
            product.name = "Product_\(colorIndex)"
            let slotZ = -span / 2 + stepZ * (Float(slot) + 0.5)
            product.position = SIMD3<Float>(boardX + facing * (clearance + 0.04), boardY + 0.011 + ph / 2, slotZ)
            section.addChild(product)
        }
    }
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
    @State private var highlightLight = Entity()

    // Panel — 1.5 m × 0.95 m, 1.8 m ahead, eye level 1.55 m, corner radius 0.055 m.
    private let panelCenter = SIMD3<Float>(0, 1.55, -1.8)
    private let panelW: Float = 1.5
    private let panelH: Float = 0.95
    private let panelCorner: Float = 0.055
    private let panelPad: Float = 0.09
    private let textZ: Float = 0.02

    // Head-locked rig rest positions.
    private let rightHandRest = SIMD3<Float>(0.19, -0.42, -0.46)
    private let leftHandRest  = SIMD3<Float>(-0.19, -0.42, -0.46)
    private let handTilt = simd_quatf(angle: -0.35, axis: SIMD3<Float>(1, 0, 0))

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

        // Head-locked rig: trolley + hands in the lower field of view.
        let rig = AnchorEntity(.head)
        rig.name = "HeadRig"
        let (trolley, basket) = makeWireTrolley()
        trolley.position = SIMD3<Float>(0, -0.55, -0.66)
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

        content.add(buildButton(name: "StartButton",    x: panelCenter.x,        y: buttonRowY, w: 0.9,  color: wgGreen))
        content.add(buildButton(name: "NextButton",     x: panelCenter.x - 0.14, y: buttonRowY, w: 0.86, color: wgGreen))
        content.add(buildButton(name: "EndButton",      x: panelCenter.x + 0.46, y: buttonRowY, w: 0.5,  color: btnRed))
        content.add(buildButton(name: "AgainButton",    x: panelCenter.x - 0.42, y: buttonRowY, w: 0.5,  color: UIColor(white: 0.4, alpha: 1)))
        content.add(buildButton(name: "ContinueButton", x: panelCenter.x + 0.28, y: buttonRowY, w: 0.66, color: wgGreen))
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

    private func setSection(_ section: Entity, on: Bool, pulse: Float = 1) {
        for child in section.children {
            guard child.name.hasPrefix("Product_"), let model = child as? ModelEntity else { continue }
            if on {
                var m = PhysicallyBasedMaterial()
                m.baseColor = .init(tint: hlGold)
                m.emissiveColor = .init(color: hlGold)
                m.emissiveIntensity = 0.8 + 1.8 * pulse
                m.roughness = .init(floatLiteral: 0.35)
                model.model?.materials = [m]
            } else {
                let idx = Int(child.name.dropFirst("Product_".count)) ?? 0
                model.model?.materials = [SimpleMaterial(color: productPalette[idx % productPalette.count], isMetallic: false)]
            }
        }
    }

    private func clearHighlight() {
        for section in sectionsByName.values { setSection(section, on: false) }
        activeHighlightName = nil
        highlightLight.isEnabled = false
    }

    @MainActor
    private func highlightSection(for step: Int) {
        clearHighlight()
        if step >= 4 {
            for section in sectionsByName.values { setSection(section, on: true, pulse: 1) }
            activeHighlightName = "*"
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_400_000_000)
                clearHighlight()
            }
            return
        }
        guard let name = Self.sectionName(for: step), let section = sectionsByName[name] else { return }
        setSection(section, on: true)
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
        let root = Entity()
        let key = DirectionalLightComponent(color: UIColor(red: 0.99, green: 0.99, blue: 1.0, alpha: 1), intensity: 2200)
        let keyE = Entity()
        keyE.components.set(key)
        keyE.look(at: SIMD3<Float>(0, 0, -6), from: SIMD3<Float>(0, 6, 2), relativeTo: nil)
        root.addChild(keyE)
        for i in 0..<6 {
            let e = Entity()
            e.components.set(PointLightComponent(color: .white, intensity: 2000, attenuationRadius: 6))
            e.position = SIMD3<Float>(0, 3.5, 0.5 - Float(i) * 2.6)
            root.addChild(e)
        }
        return root
    }

    private func buildStore() -> Entity {
        let root = Entity()
        root.name = "Store"
        let width: Float = 2.7 + 2.2   // aisle + two shelf depths
        let depth: Float = 26
        let centerZ: Float = -depth / 2 + 1.0
        let wallH: Float = 3.8

        var floorMat = PhysicallyBasedMaterial()
        if let tex = makeTiledTexture(columns: Int(width / 1.2), rows: Int(depth / 1.2),
                                      light: floorLight, dark: floorMid, grout: shelfEdge) {
            floorMat.baseColor = .init(texture: .init(tex))
        } else {
            floorMat.baseColor = .init(tint: floorLight)
        }
        floorMat.roughness = .init(floatLiteral: 0.4)
        let floor = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [floorMat])
        floor.position = SIMD3<Float>(0, 0, centerZ)
        root.addChild(floor)

        let ceiling = ModelEntity(mesh: .generatePlane(width: width, depth: depth),
                                  materials: [SimpleMaterial(color: UIColor(white: 0.98, alpha: 1), isMetallic: false)])
        ceiling.position = SIMD3<Float>(0, wallH, centerZ)
        ceiling.transform.rotation = simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(ceiling)

        var stripMat = PhysicallyBasedMaterial()
        stripMat.baseColor = .init(tint: .white)
        stripMat.emissiveColor = .init(color: .white)
        stripMat.emissiveIntensity = 3.0
        var sz: Float = 0.5
        while sz > -depth + 2 {
            let strip = ModelEntity(mesh: .generateBox(width: 0.14, height: 0.04, depth: 2.2), materials: [stripMat])
            strip.position = SIMD3<Float>(0, wallH - 0.05, sz)
            root.addChild(strip)
            sz -= 3.0
        }

        let backWall = ModelEntity(mesh: .generatePlane(width: width, depth: wallH),
                                   materials: [SimpleMaterial(color: UIColor(red: 0.95, green: 0.94, blue: 0.90, alpha: 1), isMetallic: false)])
        backWall.position = SIMD3<Float>(0, wallH / 2, -depth + 1.0)
        backWall.transform.rotation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(backWall)

        let sideMat = SimpleMaterial(color: UIColor(red: 0.93, green: 0.94, blue: 0.93, alpha: 1), isMetallic: false)
        let leftWall = ModelEntity(mesh: .generatePlane(width: depth, depth: wallH), materials: [sideMat])
        leftWall.position = SIMD3<Float>(-width / 2, wallH / 2, centerZ)
        leftWall.transform.rotation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(leftWall)
        let rightWall = ModelEntity(mesh: .generatePlane(width: depth, depth: wallH), materials: [sideMat])
        rightWall.position = SIMD3<Float>(width / 2, wallH / 2, centerZ)
        rightWall.transform.rotation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(rightWall)

        let signs = ["FRESH PRODUCE", "DAIRY & EGGS", "SNACKS", "BEVERAGES", "HEALTH & WELLNESS"]
        for (i, text) in signs.enumerated() {
            let w = Float(1.7) - Float(i) * 0.12
            root.addChild(makeAisleSign(text, width: w, at: SIMD3<Float>(0, 2.75, signZ[i])))
        }

        root.addChild(makeCheckout(at: SIMD3<Float>(0, 0, -19.0)))
        return root
    }

    // MARK: Panel entities

    private func buildPanelBacking() -> ModelEntity {
        // "Slightly opaque white border entity behind it" — sits behind, a
        // touch larger, so a soft white edge frames the panel and dark text
        // stays readable over the warm-grey aisle.
        let mesh = MeshResource.generateBox(width: panelW + 0.05, height: panelH + 0.05, depth: 0.012, cornerRadius: panelCorner + 0.01)
        var m = UnlitMaterial(color: UIColor(white: 1.0, alpha: 0.62))
        m.blending = .transparent(opacity: .init(floatLiteral: 0.62))
        let e = ModelEntity(mesh: mesh, materials: [m])
        e.name = "PanelBacking"
        e.position = SIMD3<Float>(panelCenter.x, panelCenter.y, panelCenter.z - 0.012)
        return e
    }

    private func buildPanelBorder() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: panelW + 0.018, height: panelH + 0.018, depth: 0.008, cornerRadius: panelCorner)
        let e = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: wgGreen.withAlphaComponent(0.85))])
        e.name = "PanelBorder"
        e.position = SIMD3<Float>(panelCenter.x, panelCenter.y, panelCenter.z - 0.006)
        return e
    }

    private func buildPanelGlass() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: panelW, height: panelH, depth: 0.01, cornerRadius: panelCorner)
        // Frosted glass: very light white at 0.15 alpha.
        var m = UnlitMaterial(color: UIColor(red: 0.97, green: 0.97, blue: 0.97, alpha: 0.15))
        m.blending = .transparent(opacity: .init(floatLiteral: 0.15))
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
