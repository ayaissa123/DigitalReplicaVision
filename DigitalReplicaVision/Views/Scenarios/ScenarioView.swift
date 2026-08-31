//
//  ScenarioView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//
//  The immersive "grocery shopping" experience. The participant stands still
//  and watches their digital replica push a trolley down a supermarket aisle
//  while Apple Intelligence narrates, step by step, what an ad-targeting
//  algorithm infers about them. Fully on-device (FoundationModels), no network.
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
        case .opened:
            break
        case .userCancelled:
            break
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

// MARK: - Shared palette & constants

/// Varied product colours. Deliberately excludes yellow and white so the gold
/// highlight is never confused with a product's own colour.
private let productPalette: [UIColor] = [
    .systemRed, .systemOrange, .systemGreen, .systemTeal,
    .systemBlue, .systemIndigo, .systemPurple, .systemPink,
    .systemBrown, .systemCyan
]

private let storeGreen      = UIColor(red: 0.0,  green: 0.54, blue: 0.29, alpha: 1)   // Woolworths green
private let storeSoftRed    = UIColor(red: 0.75, green: 0.15, blue: 0.15, alpha: 1)
private let highlightGold   = UIColor(red: 1.0,  green: 0.88, blue: 0.30, alpha: 1)
private let highlightGoldHi = UIColor(red: 1.0,  green: 0.95, blue: 0.60, alpha: 1)
private let skinTone        = UIColor(red: 0.87, green: 0.72, blue: 0.60, alpha: 1)

private let panelTitleColor = UIColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1)
private let panelBodyColor  = UIColor(red: 0.18, green: 0.18, blue: 0.22, alpha: 1)

// MARK: - Text helpers

/// Builds a wrapped text mesh whose wrapper origin (0,0,0) sits exactly at the
/// text's measured top-left corner, so callers can position it precisely.
private func makeTopLeftText(
    _ string: String,
    maxWidth: Float,
    fontSize: Float,
    weight: UIFont.Weight,
    color: UIColor
) -> (entity: Entity, height: Float) {
    let font = MeshResource.Font.systemFont(ofSize: CGFloat(fontSize), weight: weight)
    let frame = CGRect(x: 0, y: 0, width: CGFloat(maxWidth), height: 2.0)
    let mesh = MeshResource.generateText(
        string,
        extrusionDepth: 0.0004,
        font: font,
        containerFrame: frame,
        alignment: .left,
        lineBreakMode: .byWordWrapping
    )
    let bounds = mesh.bounds
    let glyphs = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
    glyphs.position = SIMD3<Float>(-bounds.min.x, -bounds.max.y, 0)

    let wrapper = Entity()
    wrapper.addChild(glyphs)
    return (wrapper, Float(bounds.max.y - bounds.min.y))
}

/// Centred single-line label, for badges and buttons.
private func makeCenteredText(
    _ string: String,
    fontSize: Float,
    weight: UIFont.Weight,
    color: UIColor
) -> ModelEntity {
    let font = MeshResource.Font.systemFont(ofSize: CGFloat(fontSize), weight: weight)
    let mesh = MeshResource.generateText(
        string,
        extrusionDepth: 0.0004,
        font: font,
        containerFrame: CGRect(x: 0, y: 0, width: 1.0, height: 0.3),
        alignment: .center,
        lineBreakMode: .byClipping
    )
    let bounds = mesh.bounds
    let entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
    let midX = (bounds.min.x + bounds.max.x) / 2
    let midY = (bounds.min.y + bounds.max.y) / 2
    entity.position = SIMD3<Float>(-midX, -midY, 0)
    return entity
}

private func clampText(_ s: String, _ n: Int) -> String {
    let flat = s
        .replacingOccurrences(of: "\r", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard flat.count > n else { return flat }
    return String(flat.prefix(n)).trimmingCharacters(in: .whitespacesAndNewlines) + "\u{2026}"
}

// MARK: - Environment builders

/// Bakes a tiled pattern into one texture so the floor / ceiling grid costs no
/// extra entities. Falls back to a plain tint if the context can't be made.
private func makeTiledTexture(columns: Int, rows: Int, light: UIColor, dark: UIColor, grout: UIColor) -> TextureResource? {
    let cell = 24
    let width = max(columns, 1) * cell
    let height = max(rows, 1) * cell
    guard let ctx = CGContext(
        data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    for row in 0..<rows {
        for col in 0..<columns {
            let isLight = (row + col) % 2 == 0
            ctx.setFillColor((isLight ? light : dark).cgColor)
            ctx.fill(CGRect(x: col * cell, y: row * cell, width: cell, height: cell))
        }
    }
    ctx.setStrokeColor(grout.cgColor)
    ctx.setLineWidth(2)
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

/// Wire-frame shopping trolley — thin chrome bars forming the basket edges,
/// a push handle on the participant's side, and four small wheels. Returns the
/// trolley plus an empty `basket` child that gains a small product box per step.
private func makeWireTrolley() -> (trolley: Entity, basket: Entity) {
    let trolley = Entity()
    trolley.name = "Trolley"

    let chrome = SimpleMaterial(
        color: UIColor(red: 0.85, green: 0.85, blue: 0.90, alpha: 1),
        isMetallic: true
    )
    let w: Float = 0.50   // x
    let h: Float = 0.30   // y
    let d: Float = 0.35   // z
    let t: Float = 0.012  // bar thickness

    func bar(_ size: SIMD3<Float>, _ pos: SIMD3<Float>) {
        let e = ModelEntity(mesh: .generateBox(size: size), materials: [chrome])
        e.position = pos
        trolley.addChild(e)
    }

    // 4 verticals
    for sx in [-w / 2, w / 2] {
        for sz in [-d / 2, d / 2] {
            bar(SIMD3<Float>(t, h, t), SIMD3<Float>(sx, h / 2, sz))
        }
    }
    // top + bottom rails (x-aligned and z-aligned)
    for sy in [Float(0), h] {
        bar(SIMD3<Float>(w, t, t), SIMD3<Float>(0, sy, -d / 2))
        bar(SIMD3<Float>(w, t, t), SIMD3<Float>(0, sy, d / 2))
        bar(SIMD3<Float>(t, t, d), SIMD3<Float>(-w / 2, sy, 0))
        bar(SIMD3<Float>(t, t, d), SIMD3<Float>(w / 2, sy, 0))
    }

    // Push handle across the top edge nearest the participant (+z).
    let handle = ModelEntity(
        mesh: .generateBox(size: SIMD3<Float>(w + 0.06, t * 1.8, t * 1.8)),
        materials: [chrome]
    )
    handle.position = SIMD3<Float>(0, h + 0.03, d / 2 + 0.06)
    trolley.addChild(handle)
    for sx in [-w / 2, w / 2] {
        let post = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(t, 0.09, t)), materials: [chrome])
        post.position = SIMD3<Float>(sx, h + 0.015, d / 2 + 0.03)
        trolley.addChild(post)
    }

    // Wheels
    let wheelMat = SimpleMaterial(color: UIColor(white: 0.15, alpha: 1), isMetallic: false)
    for sx in [-(w / 2 - 0.04), (w / 2 - 0.04)] {
        for sz in [-(d / 2 - 0.04), (d / 2 - 0.04)] {
            let wheel = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.03), materials: [wheelMat])
            wheel.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
            wheel.position = SIMD3<Float>(sx, -0.03, sz)
            trolley.addChild(wheel)
        }
    }

    let basket = Entity()
    basket.name = "TrolleyBasket"
    basket.position = SIMD3<Float>(0, 0.03, 0)
    trolley.addChild(basket)

    return (trolley, basket)
}

/// A simple but recognisable hand: a palm slab, four fingers, and an angled
/// thumb, all in warm skin tone. `mirrored` flips the thumb for the right hand.
private func makeHand(mirrored: Bool) -> Entity {
    let hand = Entity()
    let skin = SimpleMaterial(color: skinTone, isMetallic: false)

    let palm = ModelEntity(
        mesh: .generateBox(width: 0.090, height: 0.028, depth: 0.100, cornerRadius: 0.014),
        materials: [skin]
    )
    hand.addChild(palm)

    for i in 0..<4 {
        let finger = ModelEntity(
            mesh: .generateBox(width: 0.017, height: 0.020, depth: 0.058, cornerRadius: 0.008),
            materials: [skin]
        )
        finger.position = SIMD3<Float>(Float(-0.030 + Double(i) * 0.020), 0, -0.078)
        hand.addChild(finger)
    }

    let thumb = ModelEntity(
        mesh: .generateBox(width: 0.020, height: 0.020, depth: 0.044, cornerRadius: 0.008),
        materials: [skin]
    )
    let side: Float = mirrored ? 0.052 : -0.052
    thumb.position = SIMD3<Float>(side, 0, -0.010)
    thumb.orientation = simd_quatf(angle: mirrored ? -0.6 : 0.6, axis: SIMD3<Float>(0, 1, 0))
    hand.addChild(thumb)

    return hand
}

/// Grey capsule-bodied background shopper. The scene ticker sways these gently.
private func makeShopper(at position: SIMD3<Float>) -> Entity {
    let shopper = Entity()
    shopper.name = "Shopper"
    let mat = SimpleMaterial(color: UIColor(white: 0.62, alpha: 1), isMetallic: false)

    let legs = ModelEntity(mesh: .generateCylinder(height: 0.8, radius: 0.13), materials: [mat])
    legs.position = SIMD3<Float>(0, 0.4, 0)
    shopper.addChild(legs)

    let torso = ModelEntity(mesh: .generateCylinder(height: 0.85, radius: 0.17), materials: [mat])
    torso.position = SIMD3<Float>(0, 1.05, 0)
    shopper.addChild(torso)

    let head = ModelEntity(mesh: .generateSphere(radius: 0.12), materials: [mat])
    head.position = SIMD3<Float>(0, 1.62, 0)
    shopper.addChild(head)

    shopper.position = position
    return shopper
}

/// A small hanging aisle sign — green plate, white centred text.
private func makeAisleSign(_ text: String, at position: SIMD3<Float>) -> Entity {
    let sign = Entity()
    let width: Float = 1.2
    let height: Float = 0.3

    let plate = ModelEntity(
        mesh: .generateBox(width: width, height: height, depth: 0.03, cornerRadius: 0.02),
        materials: [UnlitMaterial(color: storeGreen)]
    )
    sign.addChild(plate)

    let mesh = MeshResource.generateText(
        text,
        extrusionDepth: 0.002,
        font: .systemFont(ofSize: 0.06, weight: .heavy),
        containerFrame: CGRect(x: 0, y: 0, width: CGFloat(width - 0.12), height: CGFloat(height - 0.06)),
        alignment: .center,
        lineBreakMode: .byClipping
    )
    let b = mesh.bounds
    let label = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
    label.position = SIMD3<Float>(-(b.min.x + b.max.x) / 2, -(b.min.y + b.max.y) / 2, 0.02)
    sign.addChild(label)

    sign.position = position
    return sign
}

/// A checkout counter prop at the end of the aisle.
private func makeCheckout(at position: SIMD3<Float>) -> Entity {
    let counter = Entity()
    counter.name = "Checkout"
    let body = ModelEntity(
        mesh: .generateBox(width: 2.2, height: 0.95, depth: 0.7, cornerRadius: 0.02),
        materials: [SimpleMaterial(color: UIColor(white: 0.92, alpha: 1), isMetallic: false)]
    )
    body.position = SIMD3<Float>(0, 0.475, 0)
    counter.addChild(body)

    let belt = ModelEntity(
        mesh: .generateBox(width: 1.4, height: 0.05, depth: 0.5),
        materials: [SimpleMaterial(color: UIColor(white: 0.35, alpha: 1), isMetallic: false)]
    )
    belt.position = SIMD3<Float>(-0.3, 0.98, 0)
    counter.addChild(belt)

    counter.position = position
    return counter
}

/// One shelving unit: a light frame, 5 white boards each with a price rail, and
/// 4 varied-shape products per level. Named "ShelfSection_<side>_<row>";
/// every product is "Product_<paletteIndex>" so its original colour can be
/// restored from its own name.
private func makeShelfSection(side: String, row: Int, xSide: Float, z: Float) -> Entity {
    let section = Entity()
    section.name = "ShelfSection_\(side)_\(row)"

    let frameDepth: Float = 0.55
    let frameHeight: Float = 2.1
    let unitWidth: Float = 1.4
    let facing: Float = xSide < 0 ? 1 : -1
    let boardX: Float = facing * (frameDepth / 2 - 0.02)

    let frame = ModelEntity(
        mesh: .generateBox(width: frameDepth, height: frameHeight, depth: unitWidth - 0.04, cornerRadius: 0.015),
        materials: [SimpleMaterial(color: UIColor(white: 0.80, alpha: 1), isMetallic: false)]
    )
    frame.position = SIMD3<Float>(0, frameHeight / 2, 0)
    section.addChild(frame)

    let levelSpacing = frameHeight / 5
    let productsPerLevel = 4
    let span = unitWidth - 0.16
    let stepZ = span / Float(productsPerLevel)

    for level in 0..<5 {
        let boardY = 0.2 + Float(level) * levelSpacing

        let board = ModelEntity(
            mesh: .generateBox(width: frameDepth - 0.03, height: 0.022, depth: unitWidth - 0.06, cornerRadius: 0.004),
            materials: [SimpleMaterial(color: UIColor(white: 0.97, alpha: 1), isMetallic: false)]
        )
        board.position = SIMD3<Float>(0, boardY, 0)
        section.addChild(board)

        let rail = ModelEntity(
            mesh: .generateBox(width: 0.008, height: 0.038, depth: unitWidth - 0.12, cornerRadius: 0.003),
            materials: [SimpleMaterial(color: UIColor(white: 0.99, alpha: 1), isMetallic: false)]
        )
        rail.position = SIMD3<Float>(boardX + facing * 0.03, boardY - 0.028, 0)
        section.addChild(rail)

        for slot in 0..<productsPerLevel {
            let shape = (level + slot) % 3
            let colorIndex = (row * 7 + level * 3 + slot * 2) % productPalette.count

            let mesh: MeshResource
            let productHeight: Float
            let clearance: Float
            switch shape {
            case 0:
                productHeight = 0.16; clearance = 0.06
                mesh = .generateBox(width: 0.11, height: productHeight, depth: 0.08, cornerRadius: 0.006)
            case 1:
                productHeight = 0.22; clearance = 0.032
                mesh = .generateCylinder(height: productHeight, radius: 0.032)
            default:
                productHeight = 0.12; clearance = 0.046
                mesh = .generateCylinder(height: productHeight, radius: 0.046)
            }

            let product = ModelEntity(mesh: mesh, materials: [SimpleMaterial(color: productPalette[colorIndex], isMetallic: false)])
            product.name = "Product_\(colorIndex)"

            let slotZ = -span / 2 + stepZ * (Float(slot) + 0.5)
            let productX = boardX + facing * (clearance + 0.03)
            let productY = boardY + 0.011 + productHeight / 2
            product.position = SIMD3<Float>(productX, productY, slotZ)
            section.addChild(product)
        }
    }

    section.position = SIMD3<Float>(xSide, 0, z)
    return section
}

// MARK: - Experience phases

private enum Phase {
    case generating, playing, end
}

// MARK: - Immersive view

struct ImmersiveExperienceView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismissImmersiveSpace) var dismissImmersiveSpace

    @State private var phase: Phase = .generating
    @State private var currentStep = 0
    @State private var steps: [ScenarioStep] = []
    @State private var loadingDots = 0
    @State private var didStart = false

    @State private var loadingTask: Task<Void, Never>? = nil
    @State private var sceneTask: Task<Void, Never>? = nil

    // Entities driven imperatively from outside the RealityView update closure.
    @State private var worldRoot = Entity()
    @State private var trolleyBasket = Entity()
    @State private var leftHand = Entity()
    @State private var rightHand = Entity()
    @State private var shopperEntities: [Entity] = []
    @State private var sectionsByName: [String: Entity] = [:]
    @State private var activeHighlightNames: Set<String> = []
    @State private var highlightLight = Entity()

    // Panel geometry.
    private let panelCenter = SIMD3<Float>(0, 1.65, -1.75)
    private let panelWidth: Float = 1.5
    private let panelHeight: Float = 0.95
    private let panelDepth: Float = 0.02
    private let panelPadding: Float = 0.11

    // Head-locked rig geometry (trolley + hands).
    private let leftHandRest  = SIMD3<Float>(-0.17, -0.40, -0.44)
    private let rightHandRest = SIMD3<Float>( 0.17, -0.40, -0.44)
    private let handTilt = simd_quatf(angle: -0.35, axis: SIMD3<Float>(1, 0, 0))

    // Walk geometry — the environment glides toward the participant to fake
    // forward motion (visionOS gives apps no steerable camera in full immersion).
    private let entryZ: Float = -1.0
    private let waypointZ: [Float] = [0.5, 1.8, 3.1, 4.4, 4.4]
    private let walkSpeed: Float = 1.0
    private let shelfDepths: [Float] = [-3.0, -4.8, -6.6, -8.4, -10.2]

    var body: some View {
        RealityView { content in
            buildScene(into: content)
        } update: { content in
            updatePanel(in: content)
            updateBadge(in: content)
            updateButtons(in: content)
        }
        .gesture(
            TapGesture()
                .targetedToAnyEntity()
                .onEnded { value in handleTap(entityName: value.entity.name) }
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

    // MARK: Scene build

    private func buildScene(into content: RealityViewContent) {
        worldRoot.name = "WorldRoot"
        worldRoot.addChild(buildStore())
        worldRoot.addChild(buildLighting())

        for (i, z) in shelfDepths.enumerated() {
            let left = makeShelfSection(side: "Left", row: i, xSide: -2.2, z: z)
            let right = makeShelfSection(side: "Right", row: i, xSide: 2.2, z: z)
            sectionsByName[left.name] = left
            sectionsByName[right.name] = right
            worldRoot.addChild(left)
            worldRoot.addChild(right)
        }

        let beam = PointLightComponent(
            color: UIColor(red: 1.0, green: 0.9, blue: 0.55, alpha: 1),
            intensity: 1400, attenuationRadius: 3.0
        )
        highlightLight.components.set(beam)
        highlightLight.isEnabled = false
        worldRoot.addChild(highlightLight)

        for pos in [SIMD3<Float>(-1.1, 0, -7.0), SIMD3<Float>(1.2, 0, -9.5), SIMD3<Float>(-0.8, 0, -11.5)] {
            let shopper = makeShopper(at: pos)
            shopperEntities.append(shopper)
            worldRoot.addChild(shopper)
        }

        worldRoot.position = SIMD3<Float>(0, 0, entryZ)
        content.add(worldRoot)

        // Head-locked rig: trolley + hands stay in view as the world glides past.
        let rig = AnchorEntity(.head)
        rig.name = "HeadRig"

        let (trolley, basket) = makeWireTrolley()
        trolley.position = SIMD3<Float>(0, -0.45, -0.62)
        rig.addChild(trolley)
        trolleyBasket = basket

        let lh = makeHand(mirrored: false)
        lh.transform = Transform(scale: .one, rotation: handTilt, translation: leftHandRest)
        rig.addChild(lh)
        leftHand = lh

        let rh = makeHand(mirrored: true)
        rh.transform = Transform(scale: .one, rotation: handTilt, translation: rightHandRest)
        rig.addChild(rh)
        rightHand = rh

        content.add(rig)

        // UI — unlit so it stays bright and readable regardless of scene light.
        content.add(buildPanelBorder())
        content.add(buildPanel())
        content.add(buildBadge())
        content.add(buildButton(name: "NextButton",     x: panelCenter.x + 0.34, y: buttonRowY, width: 0.5,  color: storeGreen))
        content.add(buildButton(name: "EndButton",      x: panelCenter.x - 0.34, y: buttonRowY, width: 0.5,  color: storeSoftRed))
        content.add(buildButton(name: "AgainButton",    x: panelCenter.x - 0.34, y: buttonRowY, width: 0.5,  color: UIColor(white: 0.35, alpha: 1)))
        content.add(buildButton(name: "ContinueButton", x: panelCenter.x + 0.34, y: buttonRowY, width: 0.5,  color: storeGreen))
    }

    private var buttonRowY: Float { panelCenter.y - panelHeight / 2 - 0.16 }

    // MARK: Generation (Apple Intelligence)

    /// Runs the 5-step Apple Intelligence generation and drops the participant
    /// straight into step 1 when it's done. Used for the first run and replays.
    @MainActor
    private func runGeneration() async {
        phase = .generating
        currentStep = 0
        steps = []
        clearAllHighlights()
        startLoadingAnimation()

        let scenario = appState.selectedScenario ?? .groceryShopping

        guard let profile = appState.persona else {
            print("[Scenario] ⚠️ no persona available — cannot generate")
            steps = ScenarioStep.placeholderSet(reason: "No profile was found for this session.")
            finishGenerating()
            return
        }

        print("[Scenario] generation started for \(scenario.rawValue)")
        let generated = await ScenarioStep.generate(for: scenario, profile: profile)
        steps = generated
        print("[Scenario] ✅ generation complete — \(steps.count) steps")
        finishGenerating()
    }

    @MainActor
    private func finishGenerating() {
        stopLoadingAnimation()
        phase = .playing
        currentStep = 0
        enterStep(0)
    }

    private func startLoadingAnimation() {
        loadingTask?.cancel()
        loadingDots = 0
        loadingTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 450_000_000)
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
        case "NextButton":
            guard phase == .playing else { return }
            if currentStep + 1 < steps.count {
                currentStep += 1
                enterStep(currentStep)
            } else {
                phase = .end
                clearAllHighlights()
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

    /// Everything that happens when a new step becomes visible: highlight its
    /// shelf section, reach the right hand out, drop a product in the trolley,
    /// and glide forward.
    @MainActor
    private func enterStep(_ index: Int) {
        highlightSection(for: index)
        animateRightHandReach()
        addTrolleyItem()
        glideWorld(to: waypointZ[min(index, waypointZ.count - 1)])
    }

    // MARK: Movement & props

    private func glideWorld(to targetZ: Float) {
        let distance = abs(targetZ - worldRoot.position.z)
        guard distance > 0.001 else { return }
        let duration = TimeInterval(distance / walkSpeed)
        let target = Transform(translation: SIMD3<Float>(0, 0, targetZ))
        worldRoot.move(to: target, relativeTo: worldRoot.parent, duration: duration, timingFunction: .easeInOut)
    }

    private func addTrolleyItem() {
        guard trolleyBasket.children.count < 5 else { return }
        let colors: [UIColor] = [.systemRed, .systemGreen, .systemBlue, .systemOrange, .systemPurple]
        let n = trolleyBasket.children.count
        let item = ModelEntity(
            mesh: .generateBox(width: 0.08, height: 0.08, depth: 0.08, cornerRadius: 0.01),
            materials: [SimpleMaterial(color: colors[n % colors.count], isMetallic: false)]
        )
        let col = n % 3
        let rowN = n / 3
        let restPos = SIMD3<Float>(Float(-0.13 + Double(col) * 0.13), 0.05, Float(-0.08 + Double(rowN) * 0.13))
        item.position = restPos
        item.scale = SIMD3<Float>(repeating: 0.001)
        trolleyBasket.addChild(item)
        item.move(
            to: Transform(scale: .one, rotation: simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)), translation: restPos),
            relativeTo: trolleyBasket, duration: 0.3, timingFunction: .easeOut
        )
    }

    private func animateRightHandReach() {
        let reach = SIMD3<Float>(rightHandRest.x, rightHandRest.y + 0.05, rightHandRest.z - 0.30)
        rightHand.move(
            to: Transform(scale: .one, rotation: handTilt, translation: reach),
            relativeTo: rightHand.parent, duration: 1.5, timingFunction: .easeInOut
        )
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            rightHand.move(
                to: Transform(scale: .one, rotation: handTilt, translation: rightHandRest),
                relativeTo: rightHand.parent, duration: 1.0, timingFunction: .easeInOut
            )
        }
    }

    // MARK: Highlighting

    private static func sectionName(for step: Int) -> String? {
        switch step {
        case 0: return "ShelfSection_Left_0"
        case 1: return "ShelfSection_Left_2"
        case 2: return "ShelfSection_Right_1"
        case 3: return "ShelfSection_Right_3"
        default: return nil   // step 5: all sections
        }
    }

    private func setSection(_ section: Entity, highlighted: Bool, bright: Bool = false) {
        for child in section.children {
            guard child.name.hasPrefix("Product_"), let model = child as? ModelEntity else { continue }
            if highlighted {
                var m = PhysicallyBasedMaterial()
                let tint = bright ? highlightGoldHi : highlightGold
                m.baseColor = .init(tint: tint)
                m.emissiveColor = .init(color: tint)
                m.emissiveIntensity = bright ? 3.0 : 2.0
                m.roughness = .init(floatLiteral: 0.3)
                model.model?.materials = [m]
            } else {
                let idx = Int(child.name.dropFirst("Product_".count)) ?? 0
                model.model?.materials = [SimpleMaterial(color: productPalette[idx % productPalette.count], isMetallic: false)]
            }
        }
    }

    private func clearAllHighlights() {
        for section in sectionsByName.values {
            setSection(section, highlighted: false)
        }
        activeHighlightNames = []
        highlightLight.isEnabled = false
    }

    @MainActor
    private func highlightSection(for step: Int) {
        clearAllHighlights()

        if step >= 4 {
            // Finale: every section pulses once, then returns to normal.
            for (name, section) in sectionsByName {
                setSection(section, highlighted: true)
                activeHighlightNames.insert(name)
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_200_000_000)
                clearAllHighlights()
            }
            return
        }

        guard let name = Self.sectionName(for: step), let section = sectionsByName[name] else { return }
        setSection(section, highlighted: true)
        activeHighlightNames = [name]
        highlightLight.position = section.position + SIMD3<Float>(0, 1.7, 0)
        highlightLight.isEnabled = true
    }

    // MARK: Continuous scene animation

    private func startSceneAnimation() {
        sceneTask?.cancel()
        let start = Date()
        sceneTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 90_000_000)
                if Task.isCancelled { break }
                let elapsed = Float(Date().timeIntervalSince(start))
                applyShopperSway(elapsed: elapsed)
                applyHighlightPulse(elapsed: elapsed)
            }
        }
    }

    private func applyShopperSway(elapsed: Float) {
        for (i, shopper) in shopperEntities.enumerated() {
            let offset = Float(i) * 1.7
            // ±3° over ~2s
            let angle = sin(elapsed * .pi + offset) * (Float.pi / 60)
            shopper.transform.rotation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 1, 0))
        }
    }

    private func applyHighlightPulse(elapsed: Float) {
        // Only pulse a single focused section (steps 1–4). The finale lights
        // every section at once — pulsing all ~240 products each tick isn't
        // worth the cost, so it just holds a steady glow.
        guard activeHighlightNames.count == 1, let name = activeHighlightNames.first,
              let section = sectionsByName[name] else { return }
        // Full gold <-> bright-gold cycle every 0.8s.
        let bright = sin(elapsed * (2 * .pi / 0.8)) > 0
        setSection(section, highlighted: true, bright: bright)
    }

    // MARK: Environment geometry

    private func buildLighting() -> Entity {
        let root = Entity()

        let key = DirectionalLightComponent(
            color: UIColor(red: 0.98, green: 0.98, blue: 1.0, alpha: 1),
            intensity: 3000
        )
        let keyEntity = Entity()
        keyEntity.components.set(key)
        keyEntity.look(at: SIMD3<Float>(0, 0, -6), from: SIMD3<Float>(0, 6, 2), relativeTo: nil)
        root.addChild(keyEntity)

        // Eight ceiling point lights along the corridor.
        for i in 0..<8 {
            let z = 1.0 - Float(i) * 2.0
            let light = Entity()
            light.components.set(PointLightComponent(color: .white, intensity: 2500, attenuationRadius: 6))
            light.position = SIMD3<Float>(0, 3.6, z)
            root.addChild(light)
        }
        return root
    }

    private func buildStore() -> Entity {
        let root = Entity()
        root.name = "Store"

        let width: Float = 7
        let depth: Float = 28
        let centerZ: Float = -depth / 2 + 1.0
        let wallHeight: Float = 3.8

        // Floor — bright tiled texture baked into one plane.
        var floorMat = PhysicallyBasedMaterial()
        if let tex = makeTiledTexture(
            columns: Int(width / 1.2), rows: Int(depth / 1.2),
            light: UIColor(red: 0.96, green: 0.96, blue: 0.95, alpha: 1),
            dark:  UIColor(red: 0.90, green: 0.90, blue: 0.91, alpha: 1),
            grout: UIColor(white: 0.62, alpha: 1)
        ) {
            floorMat.baseColor = .init(texture: .init(tex))
        } else {
            floorMat.baseColor = .init(tint: UIColor(white: 0.95, alpha: 1))
        }
        floorMat.roughness = .init(floatLiteral: 0.35)
        floorMat.metallic = .init(floatLiteral: 0.0)
        let floor = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [floorMat])
        floor.position = SIMD3<Float>(0, 0, centerZ)
        root.addChild(floor)

        // Ceiling — bright plane at y 3.8 with a baked recessed-panel grid.
        var ceilMat = PhysicallyBasedMaterial()
        if let tex = makeTiledTexture(
            columns: Int(width / 1.2), rows: Int(depth / 1.2),
            light: UIColor(white: 0.97, alpha: 1),
            dark:  UIColor(white: 0.93, alpha: 1),
            grout: UIColor(white: 0.85, alpha: 1)
        ) {
            ceilMat.baseColor = .init(texture: .init(tex))
        } else {
            ceilMat.baseColor = .init(tint: UIColor(white: 0.97, alpha: 1))
        }
        ceilMat.roughness = .init(floatLiteral: 0.9)
        let ceiling = ModelEntity(mesh: .generatePlane(width: width + 2, depth: depth), materials: [ceilMat])
        ceiling.position = SIMD3<Float>(0, wallHeight, centerZ)
        ceiling.transform.rotation = simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(ceiling)

        // Fluorescent light strips between the tile rows.
        var stripMat = PhysicallyBasedMaterial()
        stripMat.baseColor = .init(tint: .white)
        stripMat.emissiveColor = .init(color: .white)
        stripMat.emissiveIntensity = 3.5
        stripMat.metallic = .init(floatLiteral: 1.0)
        stripMat.roughness = .init(floatLiteral: 0.2)
        var stripZ: Float = 0.5
        while stripZ > -depth + 2 {
            let strip = ModelEntity(
                mesh: .generateBox(width: 0.16, height: 0.04, depth: 2.4),
                materials: [stripMat]
            )
            strip.position = SIMD3<Float>(0, wallHeight - 0.05, stripZ)
            root.addChild(strip)
            stripZ -= 3.0
        }

        // Walls.
        let backWall = ModelEntity(
            mesh: .generatePlane(width: width, depth: wallHeight),
            materials: [SimpleMaterial(color: UIColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1), isMetallic: false)]
        )
        backWall.position = SIMD3<Float>(0, wallHeight / 2, -depth + 1.0)
        backWall.transform.rotation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(1, 0, 0))
        root.addChild(backWall)

        let sideColor = SimpleMaterial(color: UIColor(red: 0.94, green: 0.93, blue: 0.91, alpha: 1), isMetallic: false)
        let leftWall = ModelEntity(mesh: .generatePlane(width: depth, depth: wallHeight), materials: [sideColor])
        leftWall.position = SIMD3<Float>(-width / 2, wallHeight / 2, centerZ)
        leftWall.transform.rotation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(leftWall)

        let rightWall = ModelEntity(mesh: .generatePlane(width: depth, depth: wallHeight), materials: [sideColor])
        rightWall.position = SIMD3<Float>(width / 2, wallHeight / 2, centerZ)
        rightWall.transform.rotation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(rightWall)

        // Aisle signs — small, high, spaced along the aisle, clear of the panel.
        let signs = ["FRESH PRODUCE", "DAIRY & EGGS", "SNACKS", "BEVERAGES", "HEALTH & WELLNESS"]
        for (i, text) in signs.enumerated() {
            root.addChild(makeAisleSign(text, at: SIMD3<Float>(0, 3.0, -2.0 - Float(i) * 4.0)))
        }

        root.addChild(makeCheckout(at: SIMD3<Float>(0, 0, -22.0)))
        return root
    }

    // MARK: UI entities

    private func buildPanel() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: panelWidth, height: panelHeight, depth: panelDepth, cornerRadius: 0.04)
        let entity = ModelEntity(
            mesh: mesh,
            materials: [UnlitMaterial(color: UIColor(red: 0.96, green: 0.96, blue: 0.98, alpha: 1))]
        )
        entity.name = "MainPanel"
        entity.position = panelCenter
        return entity
    }

    private func buildPanelBorder() -> ModelEntity {
        let mesh = MeshResource.generateBox(
            width: panelWidth + 0.03, height: panelHeight + 0.03, depth: panelDepth * 0.6, cornerRadius: 0.045
        )
        let entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: storeGreen)])
        entity.name = "PanelBorder"
        entity.position = SIMD3<Float>(panelCenter.x, panelCenter.y, panelCenter.z - 0.008)
        return entity
    }

    private func buildBadge() -> ModelEntity {
        let mesh = MeshResource.generateBox(width: 0.42, height: 0.11, depth: 0.02, cornerRadius: 0.02)
        let entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: storeGreen)])
        entity.name = "StepBadge"
        entity.position = SIMD3<Float>(panelCenter.x, panelCenter.y + panelHeight / 2 + 0.12, panelCenter.z + 0.02)
        return entity
    }

    private func buildButton(name: String, x: Float, y: Float, width: Float, color: UIColor) -> ModelEntity {
        let mesh = MeshResource.generateBox(width: width, height: 0.15, depth: 0.03, cornerRadius: 0.025)
        let entity = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: color)])
        entity.name = name
        entity.generateCollisionShapes(recursive: false)
        entity.components.set(InputTargetComponent())
        entity.components.set(HoverEffectComponent())
        entity.position = SIMD3<Float>(x, y, panelCenter.z + 0.03)
        return entity
    }

    // MARK: Per-frame content updates

    private func updatePanel(in content: RealityViewContent) {
        guard let panel = content.entities.first(where: { $0.name == "MainPanel" }) else { return }
        panel.children.removeAll()

        let contentWidth = panelWidth - panelPadding * 2
        let textZ = panelDepth / 2 + 0.006

        switch phase {
        case .generating:
            renderMessage(
                in: panel, contentWidth: contentWidth, textZ: textZ,
                eyebrow: "GENERATING",
                title: "Generating your personalised experience\(String(repeating: ".", count: loadingDots))",
                body: "Apple Intelligence is reasoning over your data profile, fully on this device. This can take up to 90 seconds."
            )
        case .playing:
            renderStep(in: panel, contentWidth: contentWidth, textZ: textZ)
        case .end:
            renderMessage(
                in: panel, contentWidth: contentWidth, textZ: textZ,
                eyebrow: "EXPERIENCE COMPLETE",
                title: "That is what the algorithm inferred about you.",
                body: "None of it was stated by you directly. Review it again, or continue to the post-experience survey."
            )
        }
    }

    private func renderMessage(in panel: Entity, contentWidth: Float, textZ: Float, eyebrow: String, title: String, body: String) {
        let gap: Float = 0.04
        let (eyebrowEntity, eyebrowH) = makeTopLeftText(eyebrow, maxWidth: contentWidth, fontSize: 0.024, weight: .semibold, color: storeGreen)
        let (titleEntity, titleH)     = makeTopLeftText(title, maxWidth: contentWidth, fontSize: 0.044, weight: .bold, color: panelTitleColor)
        let (bodyEntity, bodyH)       = makeTopLeftText(body, maxWidth: contentWidth, fontSize: 0.030, weight: .regular, color: panelBodyColor)

        let totalH = eyebrowH + gap + titleH + gap + bodyH
        let left = -contentWidth / 2
        var y = totalH / 2

        eyebrowEntity.position = SIMD3<Float>(left, y, textZ); panel.addChild(eyebrowEntity)
        y -= eyebrowH + gap
        titleEntity.position = SIMD3<Float>(left, y, textZ); panel.addChild(titleEntity)
        y -= titleH + gap
        bodyEntity.position = SIMD3<Float>(left, y, textZ); panel.addChild(bodyEntity)
    }

    private func renderStep(in panel: Entity, contentWidth: Float, textZ: Float) {
        guard currentStep < steps.count else { return }
        let step = steps[currentStep]

        let innerLeft = -panelWidth / 2 + panelPadding
        let innerTop = panelHeight / 2 - panelPadding

        let (titleEntity, titleH) = makeTopLeftText(
            clampText(step.title, 60).uppercased(),
            maxWidth: contentWidth, fontSize: 0.042, weight: .bold, color: panelTitleColor
        )
        titleEntity.position = SIMD3<Float>(innerLeft, innerTop, textZ)
        panel.addChild(titleEntity)

        let dividerY = innerTop - titleH - 0.045
        let divider = ModelEntity(
            mesh: .generateBox(width: contentWidth, height: 0.003, depth: 0.002),
            materials: [UnlitMaterial(color: UIColor(white: 0.7, alpha: 1))]
        )
        divider.position = SIMD3<Float>(0, dividerY, textZ)
        panel.addChild(divider)

        let (reasoningEntity, _) = makeTopLeftText(
            clampText(step.reasoning, 360),
            maxWidth: contentWidth, fontSize: 0.030, weight: .regular, color: panelBodyColor
        )
        reasoningEntity.position = SIMD3<Float>(innerLeft, dividerY - 0.05, textZ)
        panel.addChild(reasoningEntity)
    }

    private func updateBadge(in content: RealityViewContent) {
        guard let badge = content.entities.first(where: { $0.name == "StepBadge" }) else { return }
        badge.isEnabled = (phase == .playing && !steps.isEmpty)
        guard badge.isEnabled else { return }
        badge.children.removeAll()
        let label = makeCenteredText("Step \(currentStep + 1) of \(steps.count)", fontSize: 0.03, weight: .semibold, color: .white)
        label.position.z = 0.012
        badge.addChild(label)
    }

    private func updateButtons(in content: RealityViewContent) {
        setVisible(content, "NextButton", phase == .playing)
        setVisible(content, "EndButton", phase == .generating || phase == .playing)
        setVisible(content, "AgainButton", phase == .end)
        setVisible(content, "ContinueButton", phase == .end)

        let nextText = (currentStep + 1 < steps.count) ? "NEXT \u{2192}" : "FINISH"
        setLabel(content, "NextButton", nextText, 0.028)
        setLabel(content, "EndButton", "EXIT", 0.028)
        setLabel(content, "AgainButton", "EXPERIENCE AGAIN", 0.022)
        setLabel(content, "ContinueButton", "CONTINUE TO SURVEY", 0.02)
    }

    private func setVisible(_ content: RealityViewContent, _ name: String, _ visible: Bool) {
        content.entities.first(where: { $0.name == name })?.isEnabled = visible
    }

    private func setLabel(_ content: RealityViewContent, _ name: String, _ text: String, _ fontSize: Float) {
        guard let entity = content.entities.first(where: { $0.name == name }) else { return }
        entity.children.removeAll()
        let label = makeCenteredText(text, fontSize: fontSize, weight: .bold, color: .white)
        label.position.z = 0.02
        entity.addChild(label)
    }
}

// MARK: - Apple Intelligence step generation

struct ScenarioStep {
    let title: String
    let reasoning: String

    /// Five placeholder steps used when the model is unavailable or there is no
    /// profile — keeps the experience navigable instead of hanging.
    static func placeholderSet(reason: String) -> [ScenarioStep] {
        stepTitles.map { ScenarioStep(title: $0, reasoning: reason) }
    }

    private static let stepTitles = [
        "Entering the Store",
        "Selecting Products",
        "Brand Decisions",
        "At the Checkout",
        "What the Algorithm Knows"
    ]

    private static let stepQuestions = [
        "Your replica walks into a supermarket. Say which chain or type of store it enters and why — tie it to specific places in your location history, your economic band, and your shopping-value signals from the digest.",
        "Your replica starts filling the trolley. Name the specific aisles and product types it picks, and quote the exact searches, interests or purchases in your digest that drive each choice.",
        "Your replica reaches for a brand on the shelf. Say which price tier it takes — premium, mid, budget, or ethical — and name the exact signal in your digest behind that.",
        "Your replica is at the checkout. Say what your inferred income band and spending pattern mean for this basket: what got picked, what got skipped, what the shelves 'showed' you — citing your economic signals.",
        "Sum up what this shop just revealed about you — your values, lifestyle, money and habits — that you never typed anywhere, quoting specifics from your digest."
    ]

    /// Builds a compact, grocery-relevant digest of the profile. Passing all 11
    /// full categories overflows the on-device context window — this is the fix
    /// for the "Analysing your profile..." fallback showing on every step.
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
        // Availability check first, so an unavailable model doesn't just look
        // like five silent failures.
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

            // A FRESH session per step: each prompt is self-contained, and
            // reusing one session piles all five prompts into one transcript
            // and overflows the context window.
            let session = LanguageModelSession(instructions: instructions)
            let prompt = """
            Profile digest:
            \(profileDigest)

            \(question)
            Answer in exactly 2 sentences, referencing concrete details from the digest.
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
