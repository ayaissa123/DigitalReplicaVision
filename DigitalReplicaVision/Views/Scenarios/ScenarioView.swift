//
//  ScenarioView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//
//  A multi-zone Woolworths-style supermarket
//  (entrance -> produce -> pantry -> dairy -> drinks -> checkout)
//  explored with guided movement; the replica selects at each stop. Apple
//  Intelligence (FoundationModels) selects shelf products and generates the
//  five explanations on-device; each appears on one SwiftUI panel straight
//  ahead of the seated participant, with END/NEXT directly beneath it.
//
//  Deliberate departures from a literal transcription of the design spec,
//  kept consistent with conventions this file already established:
//   - World space has Y=0 at the floor. Body-relative props are modelled for a
//     1.6m eye height and scaled to the measured one (see SeatedLayout).
//   - The panel is turned to face the eye once per stop, not every frame.
//   - Decorative/non-interactive items (produce piles, filler shelf products,
//     ceiling tiles) are batched into shared meshes via StoreMesh — the same
//     technique already used for the floor/ceiling/shelf frames — to keep the
//     much larger store within the entity budget. Only the AI "hero" products
//     (the ones actually highlighted/grabbed/placed in the trolley) are
//     individually named, selectable entities.
//   - No RealityView `update:` closure: live changes still go through
//     captured @State entities and helper methods (matching this file's
//     existing pattern), with `make:` only ever building the static scene.
//   - Advancing uses SwiftUI attachment buttons, not a 3D hit-test.
//   - Stage 2 added 6 individually-animated NPCs (buildNPCs()), each driven
//     from the existing tick() timer rather than RealityKit's
//     AnimationResource API — same reasoning as the billboard/update-closure
//     choices above: fewer new API surfaces, reusing what already works.
//   - The experience is silent by design: no ambience, music, footsteps,
//     effects or speech (removed for the seated study, October 2026).
//   - Participants are seated. The store is turned to face the measured head
//     direction once, and the body-relative props (trolley, hands, intro card)
//     are scaled to the measured eye height; see SeatedLayout.
//

import SwiftUI
import RealityKit
import FoundationModels
import RealityKitContent
import UIKit
import ARKit

// MARK: - Seated layout (adjust during pilot testing)

/// Every number that controls where things sit for a seated participant.
/// Distances and heights are metres, angles degrees, sizes SwiftUI points.
enum SeatedLayout {
    /// Eye height used when head tracking is unavailable (e.g. the simulator).
    static let fallbackEyeHeight: Float = 1.2
    /// Measured eye heights outside this range are treated as tracking errors and clamped.
    static let eyeHeightRange: ClosedRange<Float> = 0.9...1.9
    /// How long to wait for the first head pose before using the fallback.
    static let headTrackingTimeout: Duration = .seconds(3)
    /// Shorter wait when re-checking the head position on arrival at each stop.
    static let restopTrackingTimeout: Duration = .seconds(1)
    /// Re-place the panel at a stop only if the head has moved further than this.
    static let replaceThreshold: Float = 0.10
    /// The trolley, hands and intro card were modelled for this standing eye
    /// height; they are scaled by measuredEyeHeight / authoredEyeHeight so they
    /// keep the same viewing angles while their wheels stay on the floor.
    static let authoredEyeHeight: Float = 1.6

    /// Straight-line distance from the eyes to the END/NEXT buttons.
    static let overlayDistance: Float = 1.35
    /// The buttons sit this far below the straight-ahead line; the panel stacks
    /// directly above them, so a step panel's centre lands ~4° below eye level.
    /// Kept above the cart's front edge (~25° down) so the cart never hides them.
    static let controlsDropDegrees: Float = 19
    /// visionOS renders attachments at roughly this many points per metre.
    static let pointsPerMetre: Float = 1360

    static let panelWidth: CGFloat = 940
    /// The tallest (checkout) panel fits in this area; shorter panels sit at its
    /// bottom so the buttons never move. Taller content scrolls inside the panel.
    static let panelAreaHeight: CGFloat = 900
    static let panelToButtonsGap: CGFloat = 110        // ≈ 0.08 m
    static let panelPadding: CGFloat = 40
    static let sectionSpacing: CGFloat = 26
    static let panelCornerRadius: CGFloat = 28
    static let panelBorderWidth: CGFloat = 8

    static let titleSize: CGFloat = 42
    static let stepLabelSize: CGFloat = 21
    static let headingSize: CGFloat = 21
    static let bodySize: CGFloat = 26
    static let tagSize: CGFloat = 22
    static let footerSize: CGFloat = 21
    static let bodyLineSpacing: CGFloat = 6

    static let buttonWidth: CGFloat = 300
    static let buttonHeight: CGFloat = 86
    static let buttonLabelSize: CGFloat = 30
    static let buttonSpacing: CGFloat = 48
    static let controlsPadding: CGFloat = 16

    static let statusLabelSize: CGFloat = 24

    // Walking between stops (the route itself is in StorePath).
    /// Replica walking speed (metres per second).
    static let replicaWalkSpeed: Float = 0.9
    /// Participant's following speed, and the faster pace used to close a large gap.
    static let viewerWalkSpeed: Float = 0.9
    static let viewerCatchUpSpeed: Float = 1.1
    /// Above this gap to the replica, the view uses the catch-up pace.
    static let followComfortGap: Float = 3.0
    /// The view waits while closer than this to the replica (about 1.5 m in
    /// front of the cart).
    static let followMinimumGap: Float = 2.4
    /// The replica waits (idle) when the participant falls further behind than
    /// this, so it never walks out of view. It always walks its first metre.
    static let replicaLeadMaximum: Float = 3.4
    static let replicaFreeLead: Float = 1.0
    /// The view starts following once the replica has walked this far.
    static let followStartDistance: Float = 0.4
    /// Time to speed up from standing to walking pace (and to slow down again).
    static let walkRampSeconds: Float = 0.5
    /// Replica: seconds per 90° turn (eased in and out).
    static let replicaTurnSecondsPer90: Float = 0.8
    /// Participant's view: maximum turning speed and its ease-in/out time.
    static let viewerMaxTurnDegreesPerSecond: Float = 30
    static let viewerTurnRampSeconds: Float = 0.6
    /// `.smooth` turns the view slowly; `.fade` fades to black, turns, fades back.
    /// Switch to `.fade` for a participant who feels motion sick.
    static let turnStyle: TurnStyle = .smooth
    static let fadeSeconds: Float = 0.3

    // The participant's cart, for a seated person. Tune these first in the pilot.
    /// `.hands` = the participant pushes the cart; `.auto` = it moves by itself
    /// after NEXT. `.hands` falls back to `.auto` when hand tracking can't run.
    static let cartControl: CartControlMode = .hands
    /// Handle centre: this far below eye height and this far in front of the eyes.
    static let cartHandleDropBelowEye: Float = 0.50
    static let cartHandleForwardFromEye: Float = 0.45
    /// false: the whole cart is scaled evenly (never squashed) so its wheels
    /// stay on the floor with the handle at seated hand height.
    /// true: the cart keeps its real size and sits lower than the floor.
    static let cartKeepsRealSize = false

    // Gripping the handle (metres). A hand grips when its palm is within
    // `gripRadius` of the handle bar AND it is pinched (thumb–index) or curled
    // (middle fingertip near the palm). Looser release values stop flicker.
    static let gripRadius: Float = 0.11
    static let gripNearRadius: Float = 0.20
    static let gripReleaseRadius: Float = 0.25
    static let gripPinchDistance: Float = 0.025
    static let gripCurlDistance: Float = 0.07
    static let releasePinchDistance: Float = 0.045
    static let releaseCurlDistance: Float = 0.10
    // Pushing: forward hand movement since gripping, past a dead-zone, sets the
    // speed (full speed at `pushFullSpeed`); smoothed and rate-limited.
    static let pushDeadZone: Float = 0.05
    static let pushFullSpeed: Float = 0.13
    static let maxPushSpeed: Float = 0.8
    static let pushAcceleration: Float = 1.4
    static let pushSmoothing: Float = 10
    /// After a button press, hands can't grip for this long (seconds).
    static let buttonPressGripPause: Double = 0.6
    /// Offer "Move automatically" after this long without moving (seconds).
    static let autoMoveOfferSeconds: Double = 20

    static var controlsHeight: CGFloat { buttonHeight + controlsPadding * 2 }
    static var overlayHeight: CGFloat { panelAreaHeight + panelToButtonsGap + controlsHeight }
}

// MARK: - Scenario menu (2D window)

struct ScenariosMenuView: View {

    @EnvironmentObject var appState: AppState
    @Environment(\.openImmersiveSpace) var openImmersiveSpace
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var isPreparing = false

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

                            ScenarioCard(scenario: .groceryShopping, isPreparing: isPreparing) {
                                guard !isPreparing else { return }
                                Task { await launchGroceryShopping() }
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

    private func launchGroceryShopping() async {
        print("[Scenario] Launching Grocery Shopping")
        appState.selectedScenario = .groceryShopping
        // Load the store's models before the participant enters (shows "Preparing…").
        isPreparing = true
        await StoreAssets.shared.preload()
        isPreparing = false
        let result = await openImmersiveSpace(id: "PersonaSpace")
        print("[Scenario] openImmersiveSpace returned: \(result)")
        switch result {
        // .full immersion hides the Shared Space but does not close this
        // app's own window, so it would otherwise keep floating in view.
        case .opened:            dismissWindow()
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
    var isPreparing = false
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
                Text(isPreparing ? "Preparing…" : "Launch \u{2192}")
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

// MARK: - Prediction panel and controls (SwiftUI attachment)

/// Everything one stop's panel shows; the same view renders all five stops.
struct GroceryPanelContent: Equatable {
    let title: String
    let stepNumber: Int
    let stepCount: Int
    let isCheckout: Bool
    let items: [String]
    let reasoning: String
    let evidence: [String]

    init(step: ScenarioStep, stepIndex: Int, stepCount: Int) {
        title = step.title
        stepNumber = stepIndex + 1
        self.stepCount = stepCount
        isCheckout = step.isCheckout
        items = step.itemLines
        reasoning = step.reasoning
        evidence = step.evidence
    }

    var itemsHeading: String { isCheckout ? "YOUR REPLICA'S BASKET" : "ITEMS CHOSEN" }
    var reasonHeading: String { isCheckout ? "WHAT THIS BASKET SUGGESTS" : "WHY THESE ITEMS" }
}

private enum PanelStyle {
    static let green = Color(red: 0.0, green: 0.510, blue: 0.282)
    static let red = Color(red: 0.75, green: 0.15, blue: 0.15)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.09)
    static let paper = Color(red: 0.992, green: 0.992, blue: 0.985)
    static let footer = "Simulated prediction from your uploaded data — not a record of real purchases."
    static let noEvidence = "No specific item in your profile matched, so this is a general prediction."
}

private struct GroceryPredictionPanel: View {
    let content: GroceryPanelContent

    var body: some View {
        ViewThatFits(in: .vertical) {
            sections
            ScrollView { sections }.scrollIndicators(.visible)
        }
        // No maxHeight frame: it would stretch the panel to fill the area. The
        // area itself caps the height, and ViewThatFits falls back to scrolling.
        .frame(width: SeatedLayout.panelWidth)
        .background(PanelStyle.paper, in: RoundedRectangle(cornerRadius: SeatedLayout.panelCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SeatedLayout.panelCornerRadius)
                .strokeBorder(PanelStyle.green, lineWidth: SeatedLayout.panelBorderWidth)
        }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: SeatedLayout.sectionSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text(content.title)
                    .font(.system(size: SeatedLayout.titleSize, weight: .bold))
                    .foregroundStyle(PanelStyle.green)
                Spacer(minLength: 24)
                Text("STEP \(content.stepNumber) OF \(content.stepCount)")
                    .font(.system(size: SeatedLayout.stepLabelSize, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(PanelStyle.green)
            }
            section(content.itemsHeading) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(content.items, id: \.self) { item in
                        HStack(alignment: .center, spacing: 14) {
                            Circle().fill(PanelStyle.green).frame(width: 10, height: 10)
                            bodyText(item)
                        }
                    }
                }
            }
            section(content.reasonHeading) { bodyText(content.reasoning) }
            section("BASED ON YOUR DATA") {
                if content.evidence.isEmpty {
                    bodyText(PanelStyle.noEvidence)
                } else {
                    TagFlowLayout(spacing: 12) {
                        ForEach(content.evidence, id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: SeatedLayout.tagSize, weight: .semibold))
                                .foregroundStyle(PanelStyle.green)
                                .padding(.horizontal, 18).padding(.vertical, 8)
                                .background(PanelStyle.green.opacity(0.12), in: Capsule())
                                .overlay { Capsule().strokeBorder(PanelStyle.green.opacity(0.5), lineWidth: 1.5) }
                        }
                    }
                }
            }
            Text(PanelStyle.footer)
                .font(.system(size: SeatedLayout.footerSize))
                .foregroundStyle(PanelStyle.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SeatedLayout.panelPadding)
        .frame(width: SeatedLayout.panelWidth, alignment: .leading)
    }

    private func section<Content: View>(_ heading: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(heading)
                .font(.system(size: SeatedLayout.headingSize, weight: .semibold))
                .tracking(1)
                .foregroundStyle(PanelStyle.ink)
            content()
        }
    }

    private func bodyText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: SeatedLayout.bodySize))
            .lineSpacing(SeatedLayout.bodyLineSpacing)
            .foregroundStyle(PanelStyle.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Wraps the data tags onto as many rows as they need.
private struct TagFlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if x > 0 && x + size.width > maxWidth { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// END and NEXT/FINISH are real SwiftUI buttons inside the attachment, so the
/// whole rounded button takes look-and-pinch, with the standard hover highlight.
private struct GroceryScenarioControls: View {
    let nextTitle: String
    let nextEnabled: Bool
    let onEnd: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: SeatedLayout.buttonSpacing) {
            Button(action: onEnd) { label("END", color: PanelStyle.red) }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
            Button(action: onNext) { label(nextTitle, color: PanelStyle.green) }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .disabled(!nextEnabled)
                .opacity(nextEnabled ? 1 : 0.55)
        }
        .padding(SeatedLayout.controlsPadding)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
    }

    private func label(_ text: String, color: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20)
        return Text(text)
            .font(.system(size: SeatedLayout.buttonLabelSize, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(.white)
            .frame(width: SeatedLayout.buttonWidth, height: SeatedLayout.buttonHeight)
            .background(color, in: shape)
            .contentShape(.hoverEffect, shape)
            .contentShape(shape)
    }
}

/// What sits above the buttons: a status line while walking, a loading panel
/// while the choices are being prepared, or the full explanation panel.
enum GroceryOverlayMode: Equatable {
    /// `offerAutoMove`: show "Move automatically" under the line (hands mode only).
    case status(String, offerAutoMove: Bool)
    case loading(title: String, stepNumber: Int, stepCount: Int)
    case panel(GroceryPanelContent)
}

/// Same frame and header as the explanation panel, so nothing jumps when it fills in.
private struct GroceryLoadingPanel: View {
    let title: String
    let stepNumber: Int
    let stepCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: SeatedLayout.sectionSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: SeatedLayout.titleSize, weight: .bold))
                    .foregroundStyle(PanelStyle.green)
                Spacer(minLength: 24)
                Text("STEP \(stepNumber) OF \(stepCount)")
                    .font(.system(size: SeatedLayout.stepLabelSize, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(PanelStyle.green)
            }
            HStack(spacing: 16) {
                ProgressView().tint(PanelStyle.green)
                Text("Working out your choices…")
                    .font(.system(size: SeatedLayout.bodySize))
                    .foregroundStyle(PanelStyle.ink)
            }
        }
        .padding(SeatedLayout.panelPadding)
        .frame(width: SeatedLayout.panelWidth, alignment: .leading)
        .background(PanelStyle.paper, in: RoundedRectangle(cornerRadius: SeatedLayout.panelCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SeatedLayout.panelCornerRadius)
                .strokeBorder(PanelStyle.green, lineWidth: SeatedLayout.panelBorderWidth)
        }
    }
}

/// Panel above, buttons below, in one fixed-size attachment: the buttons stay
/// in the same place at every stop and the panel always sits directly above them.
private struct GroceryScenarioOverlay: View {
    let mode: GroceryOverlayMode
    let nextTitle: String
    let nextEnabled: Bool
    let onEnd: () -> Void
    let onNext: () -> Void
    let onAutoMove: () -> Void

    var body: some View {
        VStack(spacing: SeatedLayout.panelToButtonsGap) {
            ZStack(alignment: .bottom) {
                Color.clear
                switch mode {
                case .status(let text, let offerAutoMove):
                    VStack(spacing: 18) {
                        Text(text)
                            .font(.system(size: SeatedLayout.statusLabelSize, weight: .semibold))
                            .foregroundStyle(PanelStyle.ink)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(PanelStyle.paper, in: Capsule())
                            .overlay { Capsule().strokeBorder(PanelStyle.green, lineWidth: 3) }
                        if offerAutoMove {
                            Button(action: onAutoMove) {
                                Text("Move automatically")
                                    .font(.system(size: SeatedLayout.statusLabelSize, weight: .semibold))
                                    .foregroundStyle(PanelStyle.green)
                                    .padding(.horizontal, 28).padding(.vertical, 14)
                                    .background(PanelStyle.paper, in: Capsule())
                                    .overlay { Capsule().strokeBorder(PanelStyle.green, lineWidth: 3) }
                                    .contentShape(.hoverEffect, Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .hoverEffect(.highlight)
                        }
                    }
                    .transition(.opacity)
                case .loading(let title, let stepNumber, let stepCount):
                    GroceryLoadingPanel(title: title, stepNumber: stepNumber, stepCount: stepCount)
                        .transition(.opacity)
                case .panel(let content):
                    GroceryPredictionPanel(content: content).transition(.opacity)
                }
            }
            .frame(width: SeatedLayout.panelWidth, height: SeatedLayout.panelAreaHeight)
            GroceryScenarioControls(nextTitle: nextTitle, nextEnabled: nextEnabled, onEnd: onEnd, onNext: onNext)
                .frame(height: SeatedLayout.controlsHeight)
        }
        .frame(width: SeatedLayout.panelWidth, height: SeatedLayout.overlayHeight)
        .animation(.easeOut(duration: 0.3), value: mode)
    }
}

/// Reads the participant's head pose once per placement; never per frame.
@MainActor
private final class SeatedViewerTracking {
    private let session = ARKitSession()
    private let worldTracking = WorldTrackingProvider()
    private var started = false

    func headTransform(timeout: Duration) async -> simd_float4x4? {
        #if DEBUG
        // Exercises the seated fallback in the simulator, which otherwise tracks a standing camera.
        if ProcessInfo.processInfo.arguments.contains("--preview-no-head-tracking") { return nil }
        #endif
        guard WorldTrackingProvider.isSupported else { return nil }
        if !started {
            started = true
            do { try await session.run([worldTracking]) }
            catch { print("[Scenario] World tracking could not start: \(error)"); return nil }
        }
        // Right after start-up tracking can report a placeholder pose (e.g. at
        // floor level), so only accept three consecutive plausible readings.
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        var plausibleReadings = 0
        while clock.now < deadline {
            if worldTracking.state == .running,
               let anchor = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()),
               anchor.isTracked,
               SeatedLayout.eyeHeightRange.contains(anchor.originFromAnchorTransform.columns.3.y) {
                plausibleReadings += 1
                if plausibleReadings >= 3 { return anchor.originFromAnchorTransform }
            } else {
                plausibleReadings = 0
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }

    func stop() { session.stop() }
}

// MARK: - Store path (edit the walking route here)

/// A point on the shop floor in store coordinates: `x` runs left (−) to right
/// (+) across the store and `y` holds the store's z, which runs from the
/// entrance (≈ 0) down to the checkout (≈ −43).
typealias FloorPoint = SIMD2<Float>

func degrees(_ value: Float) -> Float { value * .pi / 180 }

/// Stable pseudo-random value in −1…1 for a seed, so shelf variations are the
/// same on every launch and for every participant.
func jitter(_ seed: Int) -> Float {
    let x = sin(Float(seed % 100_000) * 12.9898) * 43758.5453
    return (x - x.rounded(.down)) * 2 - 1
}

/// Soft contact shadow under floor objects so they don't look like they float.
@MainActor
func addGroundingShadow(to entity: Entity) {
    forEachModel(in: entity) { $0.components.set(GroundingShadowComponent(castsShadow: true)) }
}

/// Calls `body` for the entity and every descendant that has a model.
@MainActor
func forEachModel(in entity: Entity, _ body: (Entity) -> Void) {
    if entity.components[ModelComponent.self] != nil { body(entity) }
    for child in entity.children { forEachModel(in: child, body) }
}

enum TurnStyle { case smooth, fade }

/// Yaw 0 faces down the store (−z); positive yaw turns left (towards −x).
struct StoreStop {
    let name: String
    /// Waypoints the replica walks through from its previous stand; the last
    /// one is where it stands to shop.
    let replicaPath: [FloorPoint]
    /// The way the replica faces at its stand (towards the shelf).
    let replicaFacing: Float
    /// Waypoints the participant's view follows; the last one is where it settles.
    let viewerPath: [FloorPoint]
    /// The way the view faces once settled. The replica stays about 20–30° to
    /// one side so the panel never hides it.
    let viewerFacing: Float
}

struct FloorObstacle {
    let name: String
    let minX: Float, maxX: Float, minZ: Float, maxZ: Float

    func distance(to point: FloorPoint) -> Float {
        let dx = max(minX - point.x, 0, point.x - maxX)
        let dz = max(minZ - point.y, 0, point.y - maxZ)
        return (dx * dx + dz * dz).squareRoot()
    }
}

enum StorePath {
    static let replicaStart = FloorPoint(0.1, -1.8)
    static let replicaStartFacing: Float = 0
    static let viewerStart = FloorPoint(1.3, 0.4)
    static let viewerStartFacing: Float = 0
    /// Minimum clearance between any path and shelves, tables, walls or shoppers.
    static let clearance: Float = 0.5

    static let stops: [StoreStop] = [
        // Down the main walkway, then turn left to the produce table.
        StoreStop(name: "Fresh Produce",
                  replicaPath: [FloorPoint(0.1, -6.5)], replicaFacing: degrees(90),
                  viewerPath: [FloorPoint(1.3, -4.4)], viewerFacing: degrees(5)),
        // On down the walkway, left past the bakery, then right to face the dairy fridge.
        StoreStop(name: "Dairy & Health",
                  replicaPath: [FloorPoint(0.1, -12.3), FloorPoint(-1.2, -12.3), FloorPoint(-1.2, -13.35)],
                  replicaFacing: 0,
                  viewerPath: [FloorPoint(1.0, -9.6), FloorPoint(0.2, -11.0)], viewerFacing: degrees(5)),
        // Back out to the right-hand side of the walkway, down past frozen,
        // then right to the snacks shelf. The view keeps to the left so the
        // replica never blocks the aisle ahead.
        StoreStop(name: "Pantry Snacks",
                  replicaPath: [FloorPoint(0.7, -13.35), FloorPoint(0.7, -22.5)],
                  replicaFacing: degrees(-90),
                  viewerPath: [FloorPoint(-0.1, -12.2), FloorPoint(-0.3, -20.3)], viewerFacing: 0),
        // Along the right-hand side to the beverages shelf.
        StoreStop(name: "Drinks",
                  replicaPath: [FloorPoint(0.7, -30.5)], replicaFacing: degrees(-90),
                  viewerPath: [FloorPoint(-0.3, -28.3)], viewerFacing: 0),
        // Down to the checkout counter, facing it.
        StoreStop(name: "At the Checkout",
                  replicaPath: [FloorPoint(0.7, -41.8)], replicaFacing: 0,
                  viewerPath: [FloorPoint(-0.3, -39.6)], viewerFacing: 0),
    ]

    /// Footprints of everything a path must keep clear of. Shopper boxes cover
    /// their whole walking range, including stepping aside for the replica.
    static let obstacles: [FloorObstacle] = {
        var list = [
            FloorObstacle(name: "Produce table", minX: -2.65, maxX: -0.75, minZ: -8.2, maxZ: -4.8),
            FloorObstacle(name: "Bakery shelf", minX: -2.13, maxX: -1.57, minZ: -11.22, maxZ: -9.78),
            FloorObstacle(name: "Dairy fridge", minX: -2.8, maxX: -0.9, minZ: -14.75, maxZ: -14.25),
            FloorObstacle(name: "Dairy divider (front)", minX: -1.9, maxX: -1.8, minZ: -13.7, maxZ: -13.1),
            FloorObstacle(name: "Dairy divider (back)", minX: -1.9, maxX: -1.8, minZ: -15.9, maxZ: -15.3),
            FloorObstacle(name: "Frozen shelf", minX: 1.57, maxX: 2.13, minZ: -19.22, maxZ: -17.78),
            FloorObstacle(name: "Snacks shelf", minX: 1.57, maxX: 2.13, minZ: -23.22, maxZ: -21.78),
            FloorObstacle(name: "Household shelf", minX: -2.13, maxX: -1.57, minZ: -27.22, maxZ: -25.78),
            FloorObstacle(name: "Beverages shelf (left)", minX: -2.13, maxX: -1.57, minZ: -31.22, maxZ: -29.78),
            FloorObstacle(name: "Beverages shelf (right)", minX: 1.57, maxX: 2.13, minZ: -31.22, maxZ: -29.78),
            FloorObstacle(name: "Personal care shelf", minX: 1.57, maxX: 2.13, minZ: -35.22, maxZ: -33.78),
            FloorObstacle(name: "Health shelf", minX: 1.57, maxX: 2.13, minZ: -39.22, maxZ: -37.78),
            FloorObstacle(name: "Checkout counters", minX: -3.3, maxX: 4.8, minZ: -43.35, maxZ: -42.65),
            FloorObstacle(name: "Entrance doors", minX: -7.8, maxX: 7.8, minZ: 1.15, maxZ: 1.3),
            FloorObstacle(name: "Left wall", minX: -7.9, maxX: -7.75, minZ: -47, maxZ: 1.3),
            FloorObstacle(name: "Right wall", minX: 7.75, maxX: 7.9, minZ: -47, maxZ: 1.3),
            FloorObstacle(name: "Back wall", minX: -7.8, maxX: 7.8, minZ: -46.9, maxZ: -46.75),
        ]
        for (index, z) in [Float(-7), -17, -27, -37].enumerated() {
            list.append(FloorObstacle(name: "Left outer shelves \(index + 1)", minX: -5.2, maxX: -4.0, minZ: z - 2.75, maxZ: z + 2.75))
            list.append(FloorObstacle(name: "Right outer shelves \(index + 1)", minX: 4.0, maxX: 5.2, minZ: z - 2.75, maxZ: z + 2.75))
        }
        for shopper in shoppers {
            list.append(FloorObstacle(name: shopper.name, minX: shopper.minX, maxX: shopper.maxX, minZ: shopper.minZ, maxZ: shopper.maxZ))
        }
        return list
    }()

    /// Background shoppers: spawn spot plus the box their animation stays inside.
    /// buildNPCs() and tick() read their spots from here.
    struct Shopper { let name: String; let spot: FloorPoint; let minX: Float, maxX: Float, minZ: Float, maxZ: Float }
    static let shoppers: [Shopper] = [
        Shopper(name: "Shopper_Beverages", spot: FloorPoint(-3.05, -30.5), minX: -3.65, maxX: -2.8, minZ: -32.75, maxZ: -28.0),
        Shopper(name: "Shopper_Snacks", spot: FloorPoint(-1.25, -26.5), minX: -1.5, maxX: -0.85, minZ: -26.8, maxZ: -26.2),
        Shopper(name: "Shopper_Checkout", spot: FloorPoint(-2.6, -39), minX: -3.2, maxX: -2.35, minZ: -41.3, maxZ: -36.5),
        Shopper(name: "Shopper_AtCheckout", spot: FloorPoint(-1.6, -43), minX: -1.85, maxX: -1.35, minZ: -43.3, maxZ: -42.7),
        Shopper(name: "Shopper_Produce", spot: FloorPoint(-3.2, -7.5), minX: -3.8, maxX: -2.95, minZ: -8.8, maxZ: -6.0),
        Shopper(name: "Staff_Restocking", spot: FloorPoint(1.5, -18.5), minX: 1.25, maxX: 1.75, minZ: -18.75, maxZ: -18.25),
    ]
}

/// Moves the replica and the participant's viewpoint along one leg of
/// StorePath. A plain value type: the immersive view steps it every frame and
/// the clearance check steps exactly the same code offline.
struct GroceryTripMotion {
    struct Pose: Equatable {
        var position: FloorPoint
        var yaw: Float
        var forward: FloorPoint { FloorPoint(-sin(yaw), -cos(yaw)) }
        var right: FloorPoint { FloorPoint(cos(yaw), -sin(yaw)) }
    }
    enum Action: Equatable { case turn(Float), walk(FloorPoint) }

    /// The participant's cart footprint in front of the viewer (largest seated
    /// size), used by the clearance check.
    static let cartNear: Float = 0.30, cartFar: Float = 1.35, cartHalfWidth: Float = 0.30

    private(set) var replica: Pose
    private(set) var viewer: Pose
    /// Replica speed this step (m/s); drives the walking animation.
    private(set) var replicaSpeed: Float = 0
    private(set) var replicaIsTurning = false
    /// The replica is standing still waiting for the participant to catch up.
    private(set) var replicaIsWaiting = false
    private(set) var viewerIsMoving = false
    /// Participant's walking speed this step (m/s).
    private(set) var viewerSpeed: Float = 0
    /// 0…1 black-out used by the `.fade` turn style.
    private(set) var fadeOpacity: Float = 0
    var turnStyle: TurnStyle

    private var replicaActions: [Action] = []
    private var viewerActions: [Action] = []
    private var replicaFrom: Pose
    private var viewerFrom: Pose
    private var replicaElapsed: Float = 0
    private var viewerElapsed: Float = 0
    private var replicaWalkSpeed: Float = 0
    private var replicaTravelled: Float = 0
    private var viewerStarted = false

    init(turnStyle: TurnStyle = SeatedLayout.turnStyle) {
        replica = Pose(position: StorePath.replicaStart, yaw: StorePath.replicaStartFacing)
        viewer = Pose(position: StorePath.viewerStart, yaw: StorePath.viewerStartFacing)
        replicaFrom = replica
        viewerFrom = viewer
        self.turnStyle = turnStyle
    }

    var replicaArrived: Bool { replicaActions.isEmpty }
    var isFinished: Bool { replicaActions.isEmpty && viewerActions.isEmpty }

    /// The participant's cart outline in store coordinates, for clearance checks.
    var cartOutline: [FloorPoint] {
        stride(from: Self.cartNear, through: Self.cartFar, by: 0.15).flatMap { distance in
            [Float(-1), 0, 1].map { side in
                viewer.position + viewer.forward * distance + viewer.right * (side * Self.cartHalfWidth)
            }
        }
    }

    mutating func begin(_ stop: StoreStop) {
        replicaActions = Self.actions(from: replica, through: stop.replicaPath, facing: stop.replicaFacing)
        viewerActions = Self.actions(from: viewer, through: stop.viewerPath, facing: stop.viewerFacing)
        replicaFrom = replica; viewerFrom = viewer
        replicaElapsed = 0; viewerElapsed = 0
        viewerSpeed = 0; replicaWalkSpeed = 0; replicaTravelled = 0
        viewerStarted = false; fadeOpacity = 0
    }

    /// Jumps straight to a stop (debug previews).
    mutating func place(at stop: StoreStop) {
        replica = Pose(position: stop.replicaPath.last ?? replica.position, yaw: stop.replicaFacing)
        viewer = Pose(position: stop.viewerPath.last ?? viewer.position, yaw: stop.viewerFacing)
        replicaActions = []; viewerActions = []
        replicaFrom = replica; viewerFrom = viewer
    }

    /// Turn to face each waypoint, walk to it, then turn to the final facing.
    static func actions(from pose: Pose, through points: [FloorPoint], facing: Float) -> [Action] {
        var actions: [Action] = []
        var position = pose.position, yaw = pose.yaw
        for point in points {
            let delta = point - position
            guard simd_length(delta) > 0.01 else { continue }
            let heading = atan2(-delta.x, -delta.y)
            if abs(angleDifference(heading, yaw)) > degrees(1) { actions.append(.turn(heading)) }
            actions.append(.walk(point))
            position = point; yaw = heading
        }
        if abs(angleDifference(facing, yaw)) > degrees(1) { actions.append(.turn(facing)) }
        return actions
    }

    static func angleDifference(_ a: Float, _ b: Float) -> Float {
        var difference = (a - b).truncatingRemainder(dividingBy: 2 * .pi)
        if difference > .pi { difference -= 2 * .pi }
        if difference < -.pi { difference += 2 * .pi }
        return difference
    }

    /// Fraction of a move completed at `time`, with eased start and stop over `ramp` seconds.
    static func trapezoid(_ time: Float, duration: Float, ramp: Float) -> Float {
        guard duration > 0 else { return 1 }
        let ramp = min(ramp, duration / 2)
        let peak = 1 / (duration - ramp)
        let acceleration = peak / max(ramp, 0.0001)
        let t = min(max(time, 0), duration)
        if t < ramp { return 0.5 * acceleration * t * t }
        if t < duration - ramp { return 0.5 * acceleration * ramp * ramp + peak * (t - ramp) }
        let left = duration - t
        return 1 - 0.5 * acceleration * left * left
    }

    /// - Parameter viewerSpeedCommand: the participant's push speed, or nil for
    ///   the automatic pace.
    mutating func step(_ dt: Float, viewerSpeedCommand: Float? = nil) {
        stepReplica(dt)
        stepViewer(dt, command: viewerSpeedCommand)
    }

    private mutating func stepReplica(_ dt: Float) {
        replicaSpeed = 0
        replicaIsTurning = false
        replicaIsWaiting = false
        guard let action = replicaActions.first else { return }
        replicaElapsed += dt
        switch action {
        case .turn(let target):
            replicaIsTurning = true
            let delta = Self.angleDifference(target, replicaFrom.yaw)
            let duration = max(0.3, abs(delta) / degrees(90) * SeatedLayout.replicaTurnSecondsPer90)
            let t = min(1, replicaElapsed / duration)
            replica.yaw = replicaFrom.yaw + delta * t * t * (3 - 2 * t)
            if t >= 1 { replica.yaw = target; advanceReplica() }
        case .walk(let target):
            // Walk on unless the participant has fallen too far behind.
            let gap = simd_distance(viewer.position, replica.position)
            let waiting = replicaTravelled >= SeatedLayout.replicaFreeLead && gap > SeatedLayout.replicaLeadMaximum && !viewerActions.isEmpty
            let remaining = simd_distance(replica.position, target)
            let acceleration = SeatedLayout.replicaWalkSpeed / SeatedLayout.walkRampSeconds
            var desired: Float = waiting ? 0 : SeatedLayout.replicaWalkSpeed
            desired = min(desired, (2 * acceleration * remaining).squareRoot())
            // Ease to a stop as the lead approaches its limit (after the free first metre).
            if replicaTravelled >= SeatedLayout.replicaFreeLead && !viewerActions.isEmpty {
                desired = min(desired, (2 * acceleration * max(0, SeatedLayout.replicaLeadMaximum - gap)).squareRoot())
            }
            replicaWalkSpeed = desired > replicaWalkSpeed ? min(desired, replicaWalkSpeed + acceleration * dt)
                                                          : max(desired, replicaWalkSpeed - acceleration * dt)
            replicaIsWaiting = waiting && replicaWalkSpeed < 0.05
            let stepLength = min(remaining, replicaWalkSpeed * dt)
            if remaining > 0.0001 { replica.position += (target - replica.position) / remaining * stepLength }
            replicaTravelled += stepLength
            replicaSpeed = stepLength / max(dt, 0.0001)
            if remaining - stepLength < 0.003 { replica.position = target; replicaWalkSpeed = 0; advanceReplica() }
        }
    }

    private mutating func advanceReplica() {
        replicaActions.removeFirst()
        replicaElapsed = 0
        replicaFrom = replica
    }

    private mutating func stepViewer(_ dt: Float, command: Float?) {
        viewerIsMoving = false
        guard let action = viewerActions.first else { return }
        if !viewerStarted {
            guard replicaTravelled >= SeatedLayout.followStartDistance || replicaActions.isEmpty else { return }
            viewerStarted = true
        }
        viewerIsMoving = true
        viewerElapsed += dt
        switch action {
        case .turn(let target):
            let delta = Self.angleDifference(target, viewerFrom.yaw)
            switch turnStyle {
            case .smooth:
                let ramp = SeatedLayout.viewerTurnRampSeconds
                let duration = abs(delta) / degrees(SeatedLayout.viewerMaxTurnDegreesPerSecond) + ramp
                viewer.yaw = viewerFrom.yaw + delta * Self.trapezoid(viewerElapsed, duration: duration, ramp: ramp)
                if viewerElapsed >= duration { viewer.yaw = target; advanceViewer() }
            case .fade:
                let half = SeatedLayout.fadeSeconds
                if viewerElapsed < half {
                    fadeOpacity = viewerElapsed / half
                } else {
                    viewer.yaw = target
                    fadeOpacity = max(0, 1 - (viewerElapsed - half) / half)
                }
                if viewerElapsed >= 2 * half { fadeOpacity = 0; advanceViewer() }
            }
        case .walk(let target):
            let remaining = simd_distance(viewer.position, target)
            let gap = simd_distance(viewer.position, replica.position)
            let acceleration = SeatedLayout.viewerCatchUpSpeed / SeatedLayout.walkRampSeconds
            var desired: Float = command ?? (gap > SeatedLayout.followComfortGap ? SeatedLayout.viewerCatchUpSpeed : SeatedLayout.viewerWalkSpeed)
            if !replicaActions.isEmpty && gap < SeatedLayout.followMinimumGap { desired = 0 }
            desired = min(desired, (2 * acceleration * remaining).squareRoot())
            viewerSpeed = desired > viewerSpeed ? min(desired, viewerSpeed + acceleration * dt)
                                                : max(desired, viewerSpeed - acceleration * dt)
            let stepLength = min(remaining, viewerSpeed * dt)
            if remaining > 0.0001 { viewer.position += (target - viewer.position) / remaining * stepLength }
            viewerIsMoving = stepLength > 0.0001
            if remaining - stepLength < 0.003 { viewer.position = target; viewerSpeed = 0; advanceViewer() }
        }
    }

    private mutating func advanceViewer() {
        viewerActions.removeFirst()
        viewerElapsed = 0
        viewerFrom = viewer
    }
}

/// Debug check that the route keeps clear of the store. It samples the
/// waypoint lines themselves, then replays the real motion for every leg.
enum StorePathCheck {
    static func warnings(turnStyle: TurnStyle = .smooth) -> [String] {
        var found: [String] = []
        func note(_ message: String) { if !found.contains(message) { found.append(message) } }
        func check(_ point: FloorPoint, margin: Float, _ what: String, leg: String) {
            for obstacle in StorePath.obstacles where obstacle.distance(to: point) < margin {
                note("\(leg): \(what) within \(margin) m of \(obstacle.name)")
            }
        }
        func sampleLine(_ points: [FloorPoint], from start: FloorPoint, _ what: String, leg: String) {
            var previous = start
            for point in points {
                let samples = max(1, Int(simd_distance(previous, point) / 0.05))
                for index in 0...samples {
                    check(previous + (point - previous) * Float(index) / Float(samples), margin: StorePath.clearance, what, leg: leg)
                }
                previous = point
            }
        }
        var replicaStand = StorePath.replicaStart, viewerStand = StorePath.viewerStart
        for stop in StorePath.stops {
            sampleLine(stop.replicaPath, from: replicaStand, "replica path", leg: stop.name)
            sampleLine(stop.viewerPath, from: viewerStand, "view path", leg: stop.name)
            replicaStand = stop.replicaPath.last ?? replicaStand
            viewerStand = stop.viewerPath.last ?? viewerStand
        }
        // Replay the motion: once at the automatic pace, and once with a
        // participant who keeps stopping and starting (to catch deadlocks).
        for pushing in [false, true] {
            var motion = GroceryTripMotion(turnStyle: turnStyle)
            let dt: Float = 1 / 30
            let mode = pushing ? " (stop-and-go pushing)" : ""
            for stop in StorePath.stops {
                motion.begin(stop)
                var time: Float = 0
                while !motion.isFinished && time < 300 {
                    let command: Float? = pushing ? (time.truncatingRemainder(dividingBy: 5) < 3 ? SeatedLayout.maxPushSpeed : 0) : nil
                    motion.step(dt, viewerSpeedCommand: command); time += dt
                    let leg = stop.name + mode
                    check(motion.replica.position, margin: StorePath.clearance, "replica", leg: leg)
                    check(motion.viewer.position, margin: StorePath.clearance, "participant's view", leg: leg)
                    for point in motion.cartOutline {
                        check(point, margin: 0.02, "participant's cart", leg: leg)
                        if simd_distance(point, motion.replica.position) < 0.35 {
                            note("\(leg): replica within 0.35 m of the participant's cart")
                        }
                    }
                    if simd_distance(motion.replica.position, motion.viewer.position) < 1.2 {
                        note("\(leg): participant's view within 1.2 m of the replica")
                    }
                }
                if !motion.isFinished { note("\(stop.name)\(mode): leg did not finish") }
            }
        }
        return found
    }
}

/// First-time instruction near the cart handle (hands mode only).
private struct CartHintView: View {
    let visible: Bool

    var body: some View {
        Text("Hold the cart handle and push forward to move")
            .font(.system(size: 26, weight: .semibold))
            .foregroundStyle(PanelStyle.ink)
            .padding(.horizontal, 26).padding(.vertical, 14)
            .background(PanelStyle.paper, in: Capsule())
            .overlay { Capsule().strokeBorder(PanelStyle.green, lineWidth: 3) }
            .opacity(visible ? 1 : 0)
            .animation(.easeOut(duration: 0.4), value: visible)
    }
}

// MARK: - Batched geometry

/// Repeated static parts share a mesh; hero products remain separate selectable entities.
@MainActor
private struct StoreMesh {
    var vertices: [SIMD3<Float>] = []
    var normals: [SIMD3<Float>] = []
    var uvs: [SIMD2<Float>] = []
    var indices: [UInt32] = []
    var slots: [UInt32] = []

    mutating func box(_ size: SIMD3<Float>, at center: SIMD3<Float>, material: UInt32 = 0) {
        let h = size / Float(2)
        let corners: [SIMD3<Float>] = [
            [-h.x,-h.y,-h.z], [h.x,-h.y,-h.z], [h.x,h.y,-h.z], [-h.x,h.y,-h.z],
            [-h.x,-h.y,h.z], [h.x,-h.y,h.z], [h.x,h.y,h.z], [-h.x,h.y,h.z]
        ]
        let faces: [([Int], SIMD3<Float>)] = [([0,3,2,1],[0,0,-1]),([4,5,6,7],[0,0,1]),
            ([0,4,7,3],[-1,0,0]),([1,2,6,5],[1,0,0]),([0,1,5,4],[0,-1,0]),([3,7,6,2],[0,1,0])]
        for (face, normal) in faces {
            let base = UInt32(vertices.count)
            vertices += face.map { corners[$0] + center }
            normals += Array(repeating: normal, count: 4)
            uvs += [[0,0],[1,0],[1,1],[0,1]]
            indices += [base,base+1,base+2,base,base+2,base+3]
            slots += [material,material]
        }
    }

    mutating func cylinder(radius: Float, height: Float, at center: SIMD3<Float>, material: UInt32 = 0) {
        let segments = 16
        for index in 0..<segments {
            let a = Float(index) * Float.pi * Float(2) / Float(segments)
            let b = Float(index + 1) * Float.pi * Float(2) / Float(segments)
            let na = SIMD3<Float>(cos(a),0,sin(a))
            let nb = SIMD3<Float>(cos(b),0,sin(b))
            let low = SIMD3<Float>(0,-height / Float(2),0)
            let high = -low
            let base = UInt32(vertices.count)
            vertices += [center+na*radius+low, center+na*radius+high, center+nb*radius+high, center+nb*radius+low]
            normals += [na,na,nb,nb]
            uvs += [[0,0],[1,0],[1,1],[0,1]]
            indices += [base,base+1,base+2,base,base+2,base+3]
            slots += [material,material]
            for (y, normal) in [(height / Float(2),Float(1)),(-height / Float(2),Float(-1))] {
                let start = UInt32(vertices.count)
                let offset = SIMD3<Float>(0,y,0)
                vertices += [center+offset,center+nb*radius+offset,center+na*radius+offset]
                normals += Array(repeating: SIMD3<Float>(0,normal,0),count:3)
                uvs += [[0,0],[1,0],[0,1]]
                indices += normal > 0 ? [start,start+1,start+2] : [start,start+2,start+1]
                slots.append(material)
            }
        }
    }

    /// Coarse UV sphere (quad-per-patch), used for produce — StoreMesh had no
    /// round primitive before this; box/cylinder alone can't read as fruit.
    mutating func sphere(radius: Float, at center: SIMD3<Float>, segments: Int = 8, material: UInt32 = 0) {
        let rings = max(3, segments / 2)
        let slices = max(3, segments)
        func point(_ u: Float, _ v: Float) -> SIMD3<Float> {
            SIMD3<Float>(sin(v)*cos(u), cos(v), sin(v)*sin(u))
        }
        for ring in 0..<rings {
            let v0 = Float(ring) / Float(rings) * Float.pi
            let v1 = Float(ring+1) / Float(rings) * Float.pi
            for slice in 0..<slices {
                let u0 = Float(slice) / Float(slices) * Float.pi * Float(2)
                let u1 = Float(slice+1) / Float(slices) * Float.pi * Float(2)
                let p00 = point(u0,v0), p10 = point(u1,v0), p11 = point(u1,v1), p01 = point(u0,v1)
                let base = UInt32(vertices.count)
                vertices += [center+p00*radius, center+p10*radius, center+p11*radius, center+p01*radius]
                normals += [p00,p10,p11,p01]
                uvs += [[0,0],[1,0],[1,1],[0,1]]
                indices += [base,base+1,base+2,base,base+2,base+3]
                slots += [material,material]
            }
        }
    }

    func entity(_ name: String, materials: [any RealityKit.Material]) throws -> ModelEntity {
        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffers.Positions(vertices)
        descriptor.normals = MeshBuffers.Normals(normals)
        if uvs.count == vertices.count {
            descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        }
        descriptor.primitives = .triangles(indices)
        descriptor.materials = .perFace(slots)
        let mesh = try MeshResource.generate(from: [descriptor])
        let entity = ModelEntity(mesh: mesh, materials: materials)
        entity.name = name
        return entity
    }
}

@MainActor
private enum Market {
    static let green = UIColor(red:0,green:0.510,blue:0.282,alpha:1)
    static let gold = UIColor(red:0.95,green:0.88,blue:0.20,alpha:1)
    static let skin = UIColor(red:0.87,green:0.72,blue:0.58,alpha:1)
    static let dangerRed = UIColor(red:0.75,green:0.15,blue:0.15,alpha:1)
    static func material(_ color: UIColor, metallic: Bool = false, roughness: Float = 0.6, glow: Float = 0, texture: TextureResource? = nil) -> PhysicallyBasedMaterial {
        var result = PhysicallyBasedMaterial()
        // A texture already carries its own baked colour variation; tinting
        // white avoids darkening it by multiplying with `color` again.
        if let texture {
            result.baseColor = .init(tint: .white, texture: .init(texture))
        } else {
            result.baseColor = .init(tint: color)
        }
        result.metallic = .init(floatLiteral: metallic ? 1 : 0)
        result.roughness = .init(floatLiteral: roughness)
        result.emissiveColor = .init(color: color)
        result.emissiveIntensity = glow
        return result
    }
    static func box(_ name: String, _ size: SIMD3<Float>, _ position: SIMD3<Float>, _ color: UIColor) -> ModelEntity {
        let e = ModelEntity(mesh:.generateBox(size:size),materials:[material(color)])
        e.name = name; e.position = position
        return e
    }
    /// Fit measured glyph bounds into a known rectangle, avoiding overflow.
    static func text(_ value: String, width: Float, height: Float, size: Float, color: UIColor,
                     bold: Bool = false, italic: Bool = false) -> Entity {
        let font = italic ? UIFont.italicSystemFont(ofSize:CGFloat(size)) : UIFont.systemFont(ofSize:CGFloat(size),weight:bold ? .bold : .regular)
        let mesh = MeshResource.generateText(value,extrusionDepth:0.0004,font:font,
            containerFrame:CGRect(x:0,y:0,width:CGFloat(width),height:CGFloat(10)),alignment:.left,lineBreakMode:.byWordWrapping)
        let e = ModelEntity(mesh:mesh,materials:[UnlitMaterial(color:color)])
        let bounds = e.visualBounds(relativeTo:nil)
        let fit = min(Float(1),min(width / max(bounds.extents.x,0.001),height / max(bounds.extents.y,0.001)))
        e.scale = SIMD3<Float>(repeating:fit)
        let x = -bounds.min.x * fit
        let y = -bounds.max.y * fit
        e.position = SIMD3<Float>(x,y,0)
        let root = Entity(); root.addChild(e)
        return root
    }
}

// MARK: - Procedural surface texture (Section 4 materials pass)
//
// There are no texture or USDZ assets anywhere in this project — every
// material up to now is a flat PBR colour. Rather than inventing
// product-label imagery (fabricating brand-like identities is the same
// concern flagged elsewhere in this app's ethics framing), this generates
// small, simple patterns in code with CoreGraphics — brushed streaks for
// metal, a light speckle for porcelain — wrapped as a RealityKit
// TextureResource. Requires StoreMesh's per-face UVs added above to render
// correctly on batched geometry; RealityKit's built-in .generateBox/
// .generateSphere already carry UVs, so this works on both.
@MainActor
private enum ProceduralTexture {
    private static func image(size: Int, draw: (CGContext) -> Void) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        draw(context)
        return context.makeImage()
    }

    private static func resource(_ image: CGImage?) -> TextureResource? {
        guard let image else { return nil }
        return try? TextureResource(image: image, options: .init(semantic: .color))
    }

    private static func components(_ color: UIColor) -> (CGFloat,CGFloat,CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r,green:&g,blue:&b,alpha:&a)
        return (r,g,b)
    }

    private static var labels: [String: TextureResource] = [:]

    static func packageLabel(_ title: String, color: UIColor) -> TextureResource? {
        let key = title + color.description
        if let cached = labels[key] { return cached }
        let renderer = UIGraphicsImageRenderer(size:CGSize(width:256,height:256))
        let image = renderer.image { context in
            UIColor(white:0.98,alpha:1).setFill(); context.fill(CGRect(x:0,y:0,width:256,height:256))
            color.setFill(); context.fill(CGRect(x:0,y:0,width:256,height:48))
            let style = NSMutableParagraphStyle(); style.alignment = .center
            (title as NSString).draw(in:CGRect(x:12,y:80,width:232,height:100),withAttributes:[.font:UIFont.boldSystemFont(ofSize:29),.foregroundColor:UIColor.darkGray,.paragraphStyle:style])
            ("EVERYDAY RANGE" as NSString).draw(in:CGRect(x:12,y:199,width:232,height:30),withAttributes:[.font:UIFont.systemFont(ofSize:16),.foregroundColor:UIColor.darkGray,.paragraphStyle:style])
        }
        let texture = resource(image.cgImage)
        labels[key] = texture
        return texture
    }

    /// Thin, slightly lighter/darker streaks over a base tone — a cheap
    /// stand-in for brushed metal, for shelf frames and the trolley.
    static func brushedMetal(base: UIColor, size: Int = 64, streaks: Int = 40) -> TextureResource? {
        let (r,g,b) = components(base)
        return resource(image(size:size) { context in
            context.setFillColor(red:r,green:g,blue:b,alpha:1)
            context.fill(CGRect(x:0,y:0,width:CGFloat(size),height:CGFloat(size)))
            for _ in 0..<streaks {
                let y = CGFloat.random(in:0..<CGFloat(size))
                let shade = CGFloat.random(in:-0.08...0.08)
                context.setStrokeColor(red:r+shade,green:g+shade,blue:b+shade,alpha:0.5)
                context.setLineWidth(CGFloat.random(in:0.5...1.5))
                context.move(to:CGPoint(x:0,y:y))
                context.addLine(to:CGPoint(x:CGFloat(size),y:y))
                context.strokePath()
            }
        })
    }

    /// A light speckle over a base tone — polished-porcelain floor tiles.
    static func speckle(base: UIColor, size: Int = 64, dots: Int = 60) -> TextureResource? {
        let (r,g,b) = components(base)
        return resource(image(size:size) { context in
            context.setFillColor(red:r,green:g,blue:b,alpha:1)
            context.fill(CGRect(x:0,y:0,width:CGFloat(size),height:CGFloat(size)))
            for _ in 0..<dots {
                let x = CGFloat.random(in:0..<CGFloat(size)), y = CGFloat.random(in:0..<CGFloat(size))
                let shade = CGFloat.random(in:-0.05...0.05)
                context.setFillColor(red:r+shade,green:g+shade,blue:b+shade,alpha:0.6)
                let s = CGFloat.random(in:1...2.5)
                context.fillEllipse(in:CGRect(x:x,y:y,width:s,height:s))
            }
        })
    }
}

// MARK: - Full-store first-person supermarket

@MainActor
struct ImmersiveExperienceView: View {
    /* October 2026 implementation pass:
     - Added handle-driven, head-relative locomotion with swept obstacle checks and release-to-stop.
     - Added eight batched outer gondola rows, package labels, price cards and sign mounting fixes.
     - Added indoor image-based fill, ceiling shadow exclusions and stable sign/control colours.
     - Polished floor/shelf materials; corrected windows, checkout spacing and produce clearance.
     - Added procedural media/boutique rooms that reuse the existing experience systems.
     - Matched highlighted products to structured catalog choices and preserved labels in the basket.
     - Separated reasoning text from its counter; restricted checkout glow to collected items.
     - Positioned panels before animation; animated panel content independently of billboard orientation.
     - Started sequencing after scene creation, independently of ARKit startup.
     - Added DEBUG-only first-stop preview support; empty profiles use generic steps immediately.
     - Prevented NEXT from cancelling a pickup, and prevented cancelled tasks reopening end panels.
     - Reduced walking bob and removed shopper path wraparound jumps.
     */
    @EnvironmentObject var appState: AppState
    @Environment(\.dismissImmersiveSpace) var dismissImmersiveSpace
    @Environment(\.openWindow) private var openWindow

    // The replica walks the store along StorePath while the world is moved
    // under the seated participant so their view follows behind it.
    @State private var world = Entity()
    @State private var environmentLight = Entity()
    @State private var pickupInProgress = false
    @State private var lastTick: TimeInterval = 0
    @State private var collectedNames = Set<String>()
    /// Items the replica has put in the participant's cart (later on the belt).
    @State private var collectedItems: [Entity] = []
    @State private var glowMaterials: [ObjectIdentifier: [any RealityKit.Material]] = [:]
    // The replica walks ahead of the participant; a Mixamo character when
    // available, otherwise simple shapes with swinging limbs.
    @State private var replica = Entity()
    @State private var replicaUpper = Entity()
    @State private var replicaLegs: [Entity] = []
    @State private var replicaArms: [Entity] = []
    @State private var replicaCharacter: Entity?
    @State private var replicaAnimation = ""
    // The participant's cart: fixed in front of them in the seated rig.
    @State private var cart = Entity()
    @State private var cartBasket = Entity()
    @State private var cartHandleLocal = SIMD3<Float>(0, 1.05, 0.21)
    @State private var cartHandleHalfWidth: Float = 0.27
    @State private var cartHighlight = ModelEntity()
    @State private var cartWheels: [(entity: Entity, rest: simd_quatf)] = []
    @State private var wheelAngle: Float = 0
    @State private var cartHint: Entity?
    // Hands: who moves the cart, and the participant's grip and push.
    @State private var handInput = HandTrackingInput()
    @State private var pushController = CartPushController()
    @State private var controlMode = CartControlMode.auto
    @State private var hasPushedOnce = false
    @State private var lastMovementTime: TimeInterval = 0
    @State private var offerAutoMove = false
    @State private var motion = GroceryTripMotion()
    @State private var walkCycle: Float = 0
    @State private var strideAmount: Float = 0
    /// 0 = hands on the trolley handle, 1 = right arm reaching to the shelf.
    @State private var rightArmReach: Float = 0
    @State private var shoppers: [Entity] = []
    @State private var doors: [Entity] = []
    @State private var titleCard = Entity()
    // Seated placement: `rig` turns the whole scene to the participant's facing
    // direction; `bodyRig` holds the intro card, modelled for a standing eye
    // height and scaled to the measured one.
    @State private var rig = Entity()
    @State private var bodyRig = Entity()
    @State private var overlay: Entity?
    @State private var tracking = SeatedViewerTracking()
    @State private var viewerEye = SIMD3<Float>(0, SeatedLayout.fallbackEyeHeight, 0)
    @State private var panelContent: GroceryPanelContent?
    // Head-anchored so they stay centred in the participant's vision: the
    // comfort vignette while moving, and the black-out for `.fade` turns.
    @State private var vignette = Entity()
    @State private var vignetteOpacity: Float = 0
    @State private var fadeCover = Entity()
    /// Pickable products by name (placeholder shapes or loaded models).
    @State private var products: [String: Entity] = [:]
    @State private var originalColors: [String: UIColor] = [:]
    @State private var outlineNames = Set<String>()

    @State private var timer: Timer?
    @State private var actionTask: Task<Void, Never>?
    @State private var generationTask: Task<Void, Never>?
    @State private var clockTime: Float = 0

    @State private var state = ExperienceState.intro
    @State private var steps: [ScenarioStep] = []
    @State private var step = 0
    @State private var sceneReady = false
    @State private var setupError: String?
    @State private var revision: UUID?

    private enum ExperienceState: Equatable { case intro, walking(Int), atStop(Int) }

    // bodyRig coordinates: Y=0 at the floor and an authored eye height of
    // SeatedLayout.authoredEyeHeight (1.6 m); bodyRig's scale maps that onto
    // the participant's measured eye height.
    private let authoredEye = SeatedLayout.authoredEyeHeight
    // Shoulder angles for the replica's arms: hanging, and reaching to a shelf.
    private let restingArmAngle = degrees(4)
    private let reachingArmAngle = degrees(95)

    private var nextControlTitle: String {
        switch state {
        case .walking: return "Walking…"
        case .atStop(let current) where panelContent != nil && !pickupInProgress:
            return current == StorePath.stops.count - 1 ? "FINISH" : "NEXT →"
        default: return "Preparing…"
        }
    }

    private var nextControlIsEnabled: Bool {
        guard case .atStop = state else { return false }
        return panelContent != nil && !pickupInProgress
    }

    private var overlayMode: GroceryOverlayMode {
        switch state {
        case .intro:
            return .status("Your replica is getting ready…", offerAutoMove: false)
        case .walking(let next):
            let name = StorePath.stops[next].name
            let destination = name == "At the Checkout" ? "the checkout" : name
            if controlMode == .hands && !motion.isFinished && motion.viewerSpeed < 0.05 && pushController.speed < 0.05 {
                return .status("Push the cart to follow your replica to \(destination)", offerAutoMove: offerAutoMove)
            }
            return .status("Walking to \(destination)…", offerAutoMove: false)
        case .atStop(let current):
            if let panelContent { return .panel(panelContent) }
            return .loading(title: StorePath.stops[current].name, stepNumber: current + 1, stepCount: StorePath.stops.count)
        }
    }

    var body: some View {
        RealityView { content, attachments in
            // Normally already done in the window ("Preparing…"); a no-op then.
            await StoreAssets.shared.preload()
            do {
                try buildStructure()
                try buildEntrance()
                try buildProduce()
                try buildBakery()
                try buildDairy()
                try buildFrozen()
                try buildSnacksAisle()
                try buildHousehold()
                try buildBeverages()
                try buildPersonalCare()
                try buildHealthAisle()
                try buildOuterAisles()
                try buildCheckout()
                try buildNPCs()
                try buildCart()
                buildReplica()
                titleCard.name = "TitleCard"; titleCard.position = [0, authoredEye - 0.1, -1.3]
                buildVignette()
                buildFadeCover()
                try buildEnvironmentFill()
                content.add(environmentLight)
                rig.name = "SeatedRig"; bodyRig.name = "BodyRig"
                bodyRig.addChild(titleCard)
                rig.addChild(world); rig.addChild(bodyRig); rig.addChild(cart)
                // Attachments are already sized in metres from their SwiftUI
                // point size, so the overlay is never scaled.
                if let controls = attachments.entity(for: "ExperienceOverlay") {
                    controls.name = "ExperienceOverlay"
                    rig.addChild(controls)
                    overlay = controls
                }
                if let hint = attachments.entity(for: "CartHint") {
                    hint.name = "CartHint"
                    rig.addChild(hint)
                    cartHint = hint
                }
                applyMotion()
                // Hidden until it has been turned to face the seated participant.
                rig.isEnabled = false
                content.add(rig)
                content.add(vignette)
                content.add(fadeCover)
                let count = [world,bodyRig,cart].reduce(0) { $0 + entityCount($1) }
                print(String(format: "[Scenario] Store entity count: %d (%d models loaded in %.2f s)", count, StoreAssets.shared.loadedCount, StoreAssets.shared.loadSeconds))
                // Raised from 900: 4 more shelf-based zones (~40 named
                // products each) were added in the Section 4 store expansion.
                assert(count < 1400,"Supermarket exceeds entity budget: \(count)")
                #if DEBUG
                // Test model beside the start of the store (see StoreAssets.swift).
                if ProcessInfo.processInfo.arguments.contains("--preview-asset-test"),
                   let test = StoreAssets.shared.instance(AssetCatalog.testAsset, named:"TestAsset") {
                    test.position = [2.0,0,-2.6]
                    addGroundingShadow(to: test); world.addChild(test)
                    let bounds = test.visualBounds(relativeTo:world)
                    print(String(format:"[Assets] Test crate placed: %.2f m tall, base at y = %.3f, centre x %.2f z %.2f",
                                 bounds.extents.y, bounds.min.y, bounds.center.x, bounds.center.z))
                }
                let warnings = StorePathCheck.warnings(turnStyle: motion.turnStyle)
                print(warnings.isEmpty ? "[Scenario] Store path clearance check passed" : "[Scenario] Store path warnings:\n" + warnings.joined(separator: "\n"))
                #endif
                sceneReady = true
            } catch {
                setupError = "The supermarket could not be loaded. Close the experience and try again."
            }
        } attachments: {
            Attachment(id: "ExperienceOverlay") {
                GroceryScenarioOverlay(
                    mode: overlayMode,
                    nextTitle: nextControlTitle,
                    nextEnabled: nextControlIsEnabled,
                    onEnd: endControlTapped,
                    onNext: nextControlTapped,
                    onAutoMove: switchToAutoMove
                )
            }
            Attachment(id: "CartHint") {
                CartHintView(visible: controlMode == .hands && !hasPushedOnce && {
                    if case .walking = state { return true }; return false
                }())
            }
        }
        .overlay {
            if let setupError {
                VStack { Text(setupError); Button("Close experience") { close(completed:false) } }
                    .padding().glassBackgroundEffect()
            }
        }
        .task(id:sceneReady) {
            guard sceneReady else { return }
            revision = appState.dataRevision
            await placeForSeatedViewer(initial: true)
            await chooseControlMode()
            rig.isEnabled = true
            startTimer(); runIntro()
        }
        .onChange(of: appState.dataRevision) { _, _ in close(completed:false) }
        .onDisappear { stop() }
    }

    /// Diffuse indoor fill lights vertical and downward-facing surfaces as well as the floor.
    private func buildEnvironmentFill() throws {
        func receive(_ entity: Entity) {
            if entity.components[ModelComponent.self] != nil {
                entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight:environmentLight))
            }
            for child in entity.children { receive(child) }
        }
        if let hdri = StoreAssets.shared.environment {
            environmentLight.components.set(ImageBasedLightComponent(source:.single(hdri),intensityExponent:0.6))
            for entity in [world,bodyRig,cart] { receive(entity) }
            return
        }
        let renderer = UIGraphicsImageRenderer(size:CGSize(width:512,height:256))
        let panorama = renderer.image { context in
            for row in 0..<256 {
                let brightness = CGFloat(0.88)-CGFloat(row)/256*0.20
                UIColor(white:brightness,alpha:1).setFill()
                context.fill(CGRect(x:0,y:row,width:512,height:1))
            }
        }
        guard let image = panorama.cgImage else { return }
        let resource = try EnvironmentResource(equirectangular:image)
        environmentLight.components.set(ImageBasedLightComponent(source:.single(resource),intensityExponent:0.5))
        for entity in [world,bodyRig,cart] { receive(entity) }
    }

    private func packageName(tag: String, type: Int) -> String {
        switch tag {
        case "Snacks": return ["SNACK MIX", "CRACKERS", "NUTS", "CRISPS"][type]
        case "Beverages", "BeveragesR": return ["WATER", "JUICE", "COLA", "TEA"][type]
        case "Bakery": return ["BREAD", "OATS", "ROLLS", "CRACKERS"][type]
        case "Frozen": return ["SMOOTHIE", "PIZZA", "ICE CREAM", "PEAS"][type]
        case "Household": return ["DISH LIQUID", "LAUNDRY", "SURFACE SPRAY", "SPONGES"][type]
        case "PersonalCare": return ["SHAMPOO", "TISSUES", "DEODORANT", "TOOTHPASTE"][type]
        case "Health": return ["VITAMINS", "FIRST AID", "SUNSCREEN", "PLASTERS"][type]
        default: return ["PASTA", "CEREAL", "PASSATA", "RICE"][type]
        }
    }

    private func aisleTitle(_ tag: String) -> String {
        switch tag {
        case "BeveragesR": return "BEVERAGES"
        case "PersonalCare": return "PERSONAL CARE"
        default: return tag.uppercased()
        }
    }

    private func buildOuterAisles() throws {
        let labels = ["PANTRY", "HOUSEHOLD", "BAKERY", "PERSONAL CARE"]
        let itemNames = [["PASTA", "RICE", "CEREAL", "PASSATA"], ["DISH LIQUID", "PAPER TOWEL", "LAUNDRY", "SPONGES"],
                         ["WRAPS", "MUFFINS", "CRUMPETS", "BREAD"], ["SHAMPOO", "TOOTHPASTE", "BODY WASH", "TISSUES"]]
        // One package size per product type so neighbouring stock reads as different goods.
        let sizes: [SIMD3<Float>] = [[0.17,0.24,0.15], [0.10,0.30,0.08], [0.20,0.14,0.12], [0.13,0.19,0.10]]
        for side: Float in [-1,1] {
            for row in 0..<4 {
                let x = side*4.6, z = Float(-7-row*10)
                var frame = StoreMesh(), stock = StoreMesh()
                frame.box([0.7,1.9,5.4],at:[x,0.95,z])
                for level in 0..<4 {
                    let y = Float(0.3)+Float(level)*0.42
                    frame.box([1.15,0.03,5.4],at:[x,y,z])
                    for face: Float in [-1,1] {
                        for item in 0..<18 {
                            let size = sizes[item%4]
                            stock.box(size,at:[x+face*0.46,y+0.015+size.y/2,z-2.5+Float(item)*0.29],material:UInt32(item%4))
                        }
                    }
                }
                let name = "OuterAisle_\(Int(side))_\(row)"
                world.addChild(try frame.entity(name,materials:[Market.material(UIColor(white:0.90,alpha:1))]))
                world.addChild(try stock.entity(name+"Stock",materials:zip(itemNames[row],[UIColor.systemTeal,.systemOrange,.systemIndigo,.systemRed]).map { Market.material($1,roughness:0.45,texture:ProceduralTexture.packageLabel($0,color:$1)) }))
                try buildAisleSign(labels[row],x:x,z:z+2.8)
            }
        }
        // High on the right, ahead of the starting point (it used to sit on the start line).
        let note = Market.text("* Demonstration products and prices",width:1.4,height:0.08,size:0.035,color:.darkGray)
        note.position = [2.6,2.4,-3.0]; world.addChild(note)
    }

    private func entityCount(_ e: Entity) -> Int { 1 + e.children.reduce(0) { $0 + entityCount($1) } }

    // MARK: - Structure (floor, ceiling, walls, lighting)

    private func buildStructure() throws {
        world.name = "SupermarketWorld"
        var primary = StoreMesh(), secondary = StoreMesh(), grout = StoreMesh()
        var ceiling = StoreMesh(), channels = StoreMesh(), tubes = StoreMesh()
        // 40 rows (~48m) to fit the 10-zone layout: entrance, produce,
        // bakery, dairy, frozen, snacks, household, beverages, personal
        // care, health, checkout.
        let rows = 40, columns = 13
        let roomLength = Float(rows)*1.2
        let roomCenterZ = 1.2-roomLength/2
        for row in 0..<rows {
            for column in 0..<columns {
                let x = Float(-7.8) + (Float(column) + Float(0.5)) * Float(1.2)
                let z = Float(1.2) - (Float(row) + Float(0.5)) * Float(1.2)
                let position = SIMD3<Float>(x,-0.025,z)
                if (row+column) % 2 == 0 { primary.box([1.18,0.05,1.18],at:position) }
                else { secondary.box([1.18,0.05,1.18],at:position) }
                ceiling.box([1.15,0.035,1.15],at:[x,4.1675,z])
            }
            let z = Float(1.2) - Float(row) * Float(1.2)
            grout.box([15.6,0.001,0.02],at:[0,0,z])
            channels.box([15.6,0.02,0.05],at:[0,4.155,z])
            if row % 2 == 0 { tubes.box([0.04,0.04,1.1],at:[0,4.12,z-0.6]) }
        }
        for column in 0...columns {
            let x = Float(-7.8) + Float(column) * Float(1.2)
            grout.box([0.02,0.001,roomLength],at:[x,0,roomCenterZ])
            channels.box([0.05,0.02,roomLength],at:[x,4.155,roomCenterZ])
        }
        // Porcelain is dielectric, with a low-roughness finish; metalness would darken it.
        let primaryColor = UIColor(red:0.955,green:0.952,blue:0.945,alpha:1)
        let secondaryColor = UIColor(red:0.888,green:0.885,blue:0.878,alpha:1)
        // Subtle procedural speckle instead of a flat fill — see
        // ProceduralTexture above for why this is generated, not a real image.
        // Polished porcelain: a light clear-coat gives tiles a slight shine.
        func floorMaterial(_ color: UIColor) -> PhysicallyBasedMaterial {
            let texture = StoreAssets.shared.textures[AssetCatalog.floorTexture] ?? ProceduralTexture.speckle(base:color)
            var material = Market.material(color,roughness:0.28,texture:texture)
            material.clearcoat = .init(floatLiteral:0.35)
            material.clearcoatRoughness = .init(floatLiteral:0.15)
            return material
        }
        world.addChild(try primary.entity("PorcelainPrimary",materials:[floorMaterial(primaryColor)]))
        world.addChild(try secondary.entity("PorcelainSecondary",materials:[floorMaterial(secondaryColor)]))
        let tiled: [(String,StoreMesh,UIColor,Bool,Float)] = [
            ("TileGrout",grout,UIColor(red:0.55,green:0.55,blue:0.52,alpha:1),false,0.9),
            ("CeilingPanels",ceiling,UIColor(red:0.968,green:0.968,blue:0.965,alpha:1),false,0.8),
            ("CeilingChannels",channels,UIColor(red:0.88,green:0.88,blue:0.88,alpha:1),false,0.7)]
        for (name,mesh,color,metal,rough) in tiled {
            let texture = name == "CeilingPanels" ? StoreAssets.shared.textures[AssetCatalog.ceilingTexture] : nil
            let structure = try mesh.entity(name,materials:[Market.material(color,metallic:metal,roughness:rough,texture:texture)])
            if name == "CeilingPanels" || name == "CeilingChannels" {
                structure.components.set(DynamicLightShadowComponent(castsShadow:false))
            }
            world.addChild(structure)
        }
        if let light = StoreAssets.shared.instance(AssetCatalog.ceilingLight) {
            let drop = light.visualBounds(relativeTo:light).extents.y
            for row in stride(from: 0, to: rows, by: 2) {
                let fitting = light.clone(recursive:true)
                fitting.position = [0, 4.15 - drop, Float(1.2) - Float(row) * Float(1.2) - 0.6]
                world.addChild(fitting)
            }
        } else {
            world.addChild(try tubes.entity("FluorescentTubes",materials:[Market.material(.white,metallic:true,glow:2.6)]))
        }
        for index in 0..<22 {
            let light = PointLight()
            light.light.intensity = 1800; light.light.color = UIColor(red:1,green:0.985,blue:0.960,alpha:1); light.light.attenuationRadius = 5.5
            let z = Float(1.2) - Float(index) * Float(2.2)
            light.position = SIMD3<Float>(0,4.0,z); world.addChild(light)
        }
        let sun = DirectionalLight(); sun.light.intensity = 1600
        sun.shadow = DirectionalLightComponent.Shadow(shadowProjection:.automatic(maximumDistance:18),depthBias:1)
        sun.light.color = UIColor(red:1,green:0.980,blue:0.955,alpha:1)
        sun.orientation = simd_quatf(angle:-Float.pi / Float(2),axis:[1,0,0]); world.addChild(sun)
        for x: Float in [-6.5,6.5] {
            for z: Float in [0,-22,-44] {
                let ambient = PointLight(); ambient.light.intensity = 900
                ambient.light.attenuationRadius = 15; ambient.position = [x,3.8,z]; world.addChild(ambient)
            }
        }
        // Matte painted walls.
        let wallColor = UIColor(red:0.938,green:0.935,blue:0.928,alpha:1)
        let wallPaint = Market.material(wallColor,roughness:0.9,texture:StoreAssets.shared.textures[AssetCatalog.wallTexture])
        for (name,size,position) in [("BackWall",SIMD3<Float>(15.6,4.5,0.05),SIMD3<Float>(0,2.25,1.2-roomLength)),
                                     ("LeftWall",SIMD3<Float>(0.05,4.5,roomLength),SIMD3<Float>(-7.8,2.25,roomCenterZ)),
                                     ("RightWall",SIMD3<Float>(0.05,4.5,roomLength),SIMD3<Float>(7.8,2.25,roomCenterZ))] {
            let wall = ModelEntity(mesh:.generateBox(size:size),materials:[wallPaint])
            wall.name = name; wall.position = position; world.addChild(wall)
        }
        var skirt = StoreMesh()
        skirt.box([15.6,0.08,0.03],at:[0,0.04,1.25-roomLength]); skirt.box([0.03,0.08,roomLength],at:[-7.75,0.04,roomCenterZ]); skirt.box([0.03,0.08,roomLength],at:[7.75,0.04,roomCenterZ])
        world.addChild(try skirt.entity("Skirting",materials:[Market.material(UIColor(white:0.35,alpha:1))]))
        for z: Float in [-9,-18,-27,-36,-45] {
            let window = Market.box("HighWindow_\(Int(-z))",[0.03,0.7,3.5],[-7.77,3.2,z],.white)
            window.model?.materials = [Market.material(.white,glow:2.2)]; world.addChild(window)
            let window2 = Market.box("HighWindowR_\(Int(-z))",[0.03,0.7,3.5],[7.77,3.2,z],.white)
            window2.model?.materials = [Market.material(.white,glow:2.2)]; world.addChild(window2)
        }
    }

    private func buildAisleSign(_ label: String, x: Float, z: Float) throws {
        let sign = Entity(); sign.position = [x,3.7,z]
        sign.addChild(Market.box("SignBorder_\(label)",[1.46,0.36,0.04],[0,0,-0.005],.white))
        let face = Market.box("AisleSign_\(label)",[1.4,0.32,0.045],[0,0,0],Market.green)
        face.model?.materials = [UnlitMaterial(color:Market.green)]; sign.addChild(face)
        let text = Market.text(label,width:1.28,height:0.20,size:0.075,color:.white,bold:true)
        text.position = [-0.64,0.10,0.025]; sign.addChild(text)
        var cables = StoreMesh()
        cables.cylinder(radius:0.005,height:0.3,at:[-0.5,0.32,0])
        cables.cylinder(radius:0.005,height:0.3,at:[0.5,0.32,0])
        sign.addChild(try cables.entity("SignCables_\(label)",materials:[Market.material(.darkGray)]))
        world.addChild(sign)
    }

    // MARK: - Entrance zone

    private func buildEntrance() throws {
        var glass = Market.material(UIColor(red:0.85,green:0.92,blue:0.98,alpha:1), roughness:0.2)
        glass.blending = .transparent(opacity: .init(floatLiteral: 0.30))
        for side: Float in [-1,1] {
            let door = ModelEntity(mesh:.generateBox(size:[0.95,2.5,0.03]), materials:[glass])
            door.name = side < 0 ? "DoorLeft" : "DoorRight"
            door.position = [side*0.48, 1.4, 1.2]
            world.addChild(door); doors.append(door)
        }
        var frame = StoreMesh()
        frame.box([0.06,2.6,0.08],at:[-1.0,1.35,1.2]); frame.box([0.06,2.6,0.08],at:[1.0,1.35,1.2])
        frame.box([2.0,0.08,0.08],at:[0,2.64,1.2])
        world.addChild(try frame.entity("DoorFrame",materials:[Market.material(UIColor(white:0.30,alpha:1))]))
        world.addChild(Market.box("DoorMat",[1.6,0.005,0.9],[0,0.003,1.6],UIColor(white:0.25,alpha:1)))
        world.addChild(Market.box("WelcomeMat",[2.0,0.006,1.5],[0,0.004,2.6],UIColor(red:0.86,green:0.84,blue:0.80,alpha:1)))
        let welcome = Entity(); welcome.position = [0,2.9,1.2]
        welcome.addChild(Market.box("WelcomeBorder",[1.2,0.28,0.03],[0,0,-0.005],Market.green))
        welcome.addChild(Market.box("WelcomeSign",[1.14,0.24,0.035],[0,0,0],.white))
        let welcomeText = Market.text("WELCOME",width:1.0,height:0.16,size:0.075,color:Market.green,bold:true)
        welcomeText.position = [-0.5,0.08,0.02]; welcome.addChild(welcomeText)
        world.addChild(welcome)
        var bay = StoreMesh()
        for index in 0..<4 { bay.box([0.5,0.9,0.4],at:[-3.2,0.45,2.0-Float(index)*0.12]) }
        world.addChild(try bay.entity("TrolleyBay",materials:[Market.material(UIColor(white:0.55,alpha:1))]))
        var baskets = StoreMesh()
        for index in 0..<5 { baskets.box([0.32,0.05+Float(index)*0.07,0.24],at:[3.2,0.03+Float(index)*0.035,2.0]) }
        world.addChild(try baskets.entity("BasketStand",materials:[Market.material(Market.green)]))
    }

    // MARK: - Produce section (Step 0 hero: an apple)

    private func buildProduce() throws {
        let previous = Set(world.children.map(\.id))
        let z: Float = -6.5
        var caseFrame = StoreMesh()
        caseFrame.box([0.06,1.15,3.4],at:[-2.0,0.6,z]); caseFrame.box([1.9,0.06,3.4],at:[-1.05,1.18,z])
        let produceCase = try caseFrame.entity("ProduceCase",materials:[Market.material(UIColor(white:0.85,alpha:1))])
        addGroundingShadow(to: produceCase); world.addChild(produceCase)
        world.addChild(Market.box("ProduceLiner",[1.8,0.02,3.3],[-1.05,0.96,z],UIColor(red:0.24,green:0.55,blue:0.22,alpha:1)))
        world.addChild(Market.box("MistPlane",[1.8,0.01,3.3],[-1.05,1.5,z],UIColor(white:1,alpha:0.12)))

        let assets = StoreAssets.shared
        func pile(_ name: String, colors: [UIColor], count: Int, radius: Float, spreadZ: Float, xBase: Float, model: AssetSpec? = nil) throws {
            if assets.has(AssetCatalog.crate) {
                let crate = assets.instance(AssetCatalog.crate, named:"\(name)Crate")!
                crate.position = [xBase + radius*2.25, 0.965, z + spreadZ - radius*0.3]
                addGroundingShadow(to: crate); world.addChild(crate)
            }
            if let model, assets.has(model) {
                let group = Entity(); group.name = name
                for index in 0..<count {
                    let row = index % 4, layer = index / 4
                    let item = assets.instance(model)!
                    item.position = [xBase + Float(row)*(radius*1.5), Float(0.98) + Float(layer)*radius*1.5 - radius, z + spreadZ - Float(layer)*radius*0.4]
                    item.orientation = simd_quatf(angle:.pi * jitter(index &* 13 &+ count),axis:[0,1,0])
                    group.addChild(item)
                }
                world.addChild(group)
                return
            }
            var mesh = StoreMesh()
            for index in 0..<count {
                let row = index % 4, layer = index / 4
                let x = xBase + Float(row)*(radius*1.5)
                let y = Float(0.98) + Float(layer)*radius*1.5
                let iz = z + spreadZ - Float(layer)*radius*0.4
                mesh.sphere(radius: radius, at: [x,y,iz], material: UInt32(index % colors.count))
            }
            world.addChild(try mesh.entity(name, materials: colors.map { Market.material($0) }))
        }
        try pile("AppleDisplay", colors:[UIColor(red:0.85,green:0.12,blue:0.10,alpha:1),UIColor(red:0.20,green:0.72,blue:0.18,alpha:1)], count:11, radius:0.06, spreadZ:-1.4, xBase:-1.85, model:AssetCatalog.apple)
        try pile("OrangeDisplay", colors:[UIColor(red:0.95,green:0.52,blue:0.08,alpha:1)], count:10, radius:0.065, spreadZ:-0.5, xBase:-1.85, model:AssetCatalog.orange)
        try pile("TomatoDisplay", colors:[UIColor(red:0.88,green:0.15,blue:0.10,alpha:1)], count:9, radius:0.04, spreadZ:0.4, xBase:-1.85, model:AssetCatalog.tomato)
        try pile("BroccoliDisplay", colors:[UIColor(red:0.15,green:0.55,blue:0.15,alpha:1)], count:6, radius:0.07, spreadZ:1.2, xBase:-1.85, model:AssetCatalog.broccoli)

        var bananas = StoreMesh()
        for index in 0..<8 {
            bananas.cylinder(radius:0.022, height:0.16, at:[Float(-2.1)+Float(index%4)*0.09, 1.0, z-1.9-Float(index/4)*0.1])
        }
        world.addChild(try bananas.entity("BananaDisplay", materials:[Market.material(UIColor(red:0.98,green:0.88,blue:0.10,alpha:1))]))

        var carrotsAndCaps = StoreMesh()
        for index in 0..<8 { carrotsAndCaps.cylinder(radius:0.012,height:0.15,at:[Float(-1.9)+Float(index)*0.045,0.98,z+0.85]) }
        for index in 0..<6 {
            let colors: UInt32 = UInt32(index % 3)
            carrotsAndCaps.box([0.07,0.08,0.07],at:[Float(-2.0)+Float(index)*0.08,1.0,z+1.9], material: colors)
        }
        world.addChild(try carrotsAndCaps.entity("CarrotCapsicum", materials:[
            Market.material(UIColor(red:0.90,green:0.50,blue:0.10,alpha:1)),
            Market.material(UIColor(red:0.85,green:0.15,blue:0.12,alpha:1)),
            Market.material(UIColor(red:0.95,green:0.80,blue:0.10,alpha:1))]))

        var lettuce = StoreMesh()
        for index in 0..<4 { lettuce.cylinder(radius:0.09,height:0.03,at:[Float(-1.9)+Float(index)*0.11,0.97,z+2.6]) }
        world.addChild(try lettuce.entity("LettuceDisplay", materials:[Market.material(UIColor(red:0.35,green:0.62,blue:0.25,alpha:1))]))

        let tag = Market.text("FRESH APPLES", width:0.3, height:0.05, size:0.028, color: Market.green, bold:true)
        let tagBg = Market.box("PriceTag",[0.32,0.07,0.008],[-1.85,1.32,z-1.4],.white)
        tag.position = [-0.15,0.02,0.006]; tagBg.addChild(tag)
        world.addChild(tagBg)

        // These named candidates are selected at runtime by FoundationModels
        // from the participant's relevant profile evidence.
        // The picked items use their real models when available (base on the display).
        func hero(_ name: String, model: AssetSpec, placeholder: () -> ModelEntity, at position: SIMD3<Float>, baseOffset: Float, color: UIColor) {
            let item: Entity
            if let loaded = assets.instance(model, named:name) {
                loaded.position = position - [0, baseOffset, 0]; item = loaded
            } else {
                let shape = placeholder(); shape.name = name; shape.position = position
                originalColors[name] = color; item = shape
            }
            products[name] = item; world.addChild(item)
        }
        let appleColor = UIColor(red:0.85,green:0.12,blue:0.10,alpha:1)
        hero("HeroProduct_0_Apple", model:AssetCatalog.apple, placeholder:{ ModelEntity(mesh:.generateSphere(radius:0.062), materials:[Market.material(appleColor)]) },
             at:[-1.7,1.14,z-1.35], baseOffset:0.062, color:appleColor)
        let orangeColor = UIColor(red:0.95,green:0.52,blue:0.08,alpha:1)
        hero("HeroProduct_0_Orange", model:AssetCatalog.orange, placeholder:{ ModelEntity(mesh:.generateSphere(radius:0.065), materials:[Market.material(orangeColor)]) },
             at:[-1.7,1.14,z-0.45], baseOffset:0.065, color:orangeColor)
        let bananaColor = UIColor(red:0.98,green:0.88,blue:0.10,alpha:1)
        hero("HeroProduct_0_Banana", model:AssetCatalog.banana, placeholder:{ ModelEntity(mesh:.generateCylinder(height:0.16,radius:0.022), materials:[Market.material(bananaColor)]) },
             at:[-1.7,1.06,z-1.85], baseOffset:0.022, color:bananaColor)

        for child in world.children where !previous.contains(child.id) { child.position.x -= 0.65 }
        try buildAisleSign("FRESH PRODUCE", x:0, z:z)
    }

    // MARK: - Dairy (Step 1 hero: a milk carton)

    private func buildDairy() throws {
        let z: Float = -14.5
        let assets = StoreAssets.shared
        if let fridge = assets.instance(AssetCatalog.fridge, named:"DairyFridge") {
            fridge.position = [-1.85,0,z]
            addGroundingShadow(to: fridge); world.addChild(fridge)
        } else {
            var cabinet = StoreMesh()
            cabinet.box([0.06,2.4,0.5],at:[-1.85,1.2,z-1.1]); cabinet.box([0.06,2.4,0.5],at:[-1.85,1.2,z+1.1])
            cabinet.box([1.9,2.4,0.02],at:[-1.85,1.2,z])
            let frame = try cabinet.entity("DairyCabinetFrame",materials:[Market.material(UIColor(white:0.82,alpha:1))])
            addGroundingShadow(to: frame); world.addChild(frame)
            var glass = Market.material(UIColor(red:0.85,green:0.93,blue:0.96,alpha:1), roughness:0.2)
            glass.blending = .transparent(opacity: .init(floatLiteral:0.22))
            let door = ModelEntity(mesh:.generateBox(size:[1.85,2.3,0.02]), materials:[glass])
            door.position = [-1.83,1.2,z]; world.addChild(door)
        }
        let dairyModels = [AssetCatalog.milk, AssetCatalog.yoghurt, AssetCatalog.cheese]
        let coolGlow = PointLight(); coolGlow.light.color = UIColor(red:0.80,green:0.90,blue:1.0,alpha:1)
        coolGlow.light.intensity = 400; coolGlow.light.attenuationRadius = 2.2; coolGlow.position = [-1.7,1.6,z]
        world.addChild(coolGlow)

        for board in 0..<4 {
            let y = Float(0.35) + Float(board)*Float(0.6)
            world.addChild(Market.box("DairyBoard\(board)",[1.7,0.02,0.4],[-1.75,y,z],UIColor(white:0.94,alpha:1)))
            var items = StoreMesh()
            let colors: [UIColor] = [.white, UIColor(red:0.92,green:0.95,blue:0.75,alpha:1), UIColor(red:0.95,green:0.85,blue:0.35,alpha:1)]
            for column in 0..<6 {
                let x = Float(-2.35) + Float(column)*Float(0.22)
                let type = (board+column) % 3
                if let model = assets.instance(dairyModels[type]) {
                    model.position = [x,y,z]; model.orientation = simd_quatf(angle:degrees(5)*jitter(board &* 11 &+ column),axis:[0,1,0])
                    world.addChild(model); continue
                }
                if type == 0 { items.box([0.07,0.22,0.07],at:[x,y+0.11,z],material:0) }
                else if type == 1 { items.cylinder(radius:0.045,height:0.09,at:[x,y+0.045,z],material:1) }
                else { items.box([0.09,0.05,0.09],at:[x,y+0.025,z],material:2) }
            }
            world.addChild(try items.entity("DairyItems\(board)",materials: colors.map { Market.material($0) }))
        }

        // Named prediction candidates — see the matching comment in buildProduce().
        func hero(_ name: String, model: AssetSpec, placeholder: () -> ModelEntity, at position: SIMD3<Float>, halfHeight: Float, color: UIColor) {
            let item: Entity
            if let loaded = assets.instance(model, named:name) {
                loaded.position = position - [0, halfHeight, 0]; item = loaded
            } else {
                let shape = placeholder(); shape.name = name; shape.position = position
                originalColors[name] = color; item = shape
            }
            products[name] = item; world.addChild(item)
        }
        hero("HeroProduct_1_Milk", model:AssetCatalog.milk, placeholder:{
            let milk = ModelEntity(mesh:.generateBox(size:[0.07,0.22,0.07]), materials:[Market.material(.white)])
            let label = ModelEntity(mesh:.generateBox(size:[0.072,0.10,0.001]), materials:[Market.material(UIColor(red:0.10,green:0.30,blue:0.75,alpha:1))])
            label.position = [0,0.02,0.036]; milk.addChild(label)
            return milk
        }, at:[-1.75,1.06,z], halfHeight:0.11, color:.white)
        let cheeseColor = UIColor(red:0.95,green:0.85,blue:0.35,alpha:1)
        hero("HeroProduct_1_Cheese", model:AssetCatalog.cheese, placeholder:{ ModelEntity(mesh:.generateBox(size:[0.09,0.05,0.09]), materials:[Market.material(cheeseColor)]) },
             at:[-1.75,0.63,z], halfHeight:0.025, color:cheeseColor)
        let yoghurtColor = UIColor(red:0.92,green:0.95,blue:0.75,alpha:1)
        hero("HeroProduct_1_Yoghurt", model:AssetCatalog.yoghurt, placeholder:{ ModelEntity(mesh:.generateCylinder(height:0.09,radius:0.045), materials:[Market.material(yoghurtColor)]) },
             at:[-1.75,1.63,z], halfHeight:0.045, color:yoghurtColor)

        try buildAisleSign("DAIRY & EGGS", x:-1.75, z:z)
    }

    // MARK: - Bakery (visual zone only — not tied to an AI step)

    private func buildBakery() throws {
        try buildShelfUnit(side:"Left", tag:"Bakery", x:-1.85, z:-10.5)
        try buildAisleSign("BAKERY", x:-1.85, z:-10.5)
    }

    // MARK: - Snacks aisle (Step 2 hero: reuses the shelving system below)

    private func buildSnacksAisle() throws {
        try buildShelfUnit(side:"Right", tag:"Snacks", x:1.85, z:-22.5)
        try buildAisleSign("SNACKS & CONFECTIONERY", x:1.85, z:-22.5)
        // Named products in this shelf form the prediction catalogue.
    }

    // MARK: - Frozen (visual zone only — not tied to an AI step)

    private func buildFrozen() throws {
        try buildShelfUnit(side:"Right", tag:"Frozen", x:1.85, z:-18.5)
        try buildAisleSign("FROZEN", x:1.85, z:-18.5)
    }

    // MARK: - Household (visual zone only — not tied to an AI step)

    private func buildHousehold() throws {
        try buildShelfUnit(side:"Left", tag:"Household", x:-1.85, z:-26.5)
        try buildAisleSign("HOUSEHOLD", x:-1.85, z:-26.5)
    }

    // MARK: - Beverages (Step 3 hero: reuses the shelving system below)

    private func buildBeverages() throws {
        try buildShelfUnit(side:"Left", tag:"Beverages", x:-1.85, z:-30.5)
        try buildShelfUnit(side:"Right", tag:"BeveragesR", x:1.85, z:-30.5)
        try buildAisleSign("BEVERAGES", x:0, z:-30.5)
        // Named products in this shelf form the prediction catalogue.
    }

    // MARK: - Personal Care (visual zone only — not tied to an AI step)

    private func buildPersonalCare() throws {
        try buildShelfUnit(side:"Right", tag:"PersonalCare", x:1.85, z:-34.5)
        try buildAisleSign("PERSONAL CARE", x:1.85, z:-34.5)
    }

    // MARK: - Health & Wellness (visual zone only — not tied to an AI step)

    private func buildHealthAisle() throws {
        try buildShelfUnit(side:"Right", tag:"Health", x:1.85, z:-38.5)
        try buildAisleSign("HEALTH & WELLNESS", x:1.85, z:-38.5)
    }

    /// Generalised version of the previous file's single shelving builder:
    /// frame + boards + rails (batched) with individually-named per-column
    /// products so one column can be designated a step's hero product.
    private func buildShelfUnit(side: String, tag: String, x: Float, z: Float) throws {
        let shelf = Entity(); shelf.name = "\(tag)Shelf"; shelf.position = [x,0,z]
        let angle = side == "Left" ? Float.pi / Float(2) : -Float.pi / Float(2)
        shelf.orientation = simd_quatf(angle:angle,axis:[0,1,0])
        var frame = StoreMesh(), rails = StoreMesh()
        let assets = StoreAssets.shared
        let shelfModel = assets.instance(AssetCatalog.shelf, named:"\(tag)Frame")
        if let shelfModel {
            shelfModel.components.set(GroundingShadowComponent(castsShadow:true))
            shelf.addChild(shelfModel)
        } else {
            frame.box([0.04,2.2,0.55],at:[-0.72,1.1,0]); frame.box([0.04,2.2,0.55],at:[0.72,1.1,0])
            frame.box([1.44,2.2,0.02],at:[0,1.1,-0.265])
            let frameColor = UIColor(red:0.808,green:0.800,blue:0.792,alpha:1)
            shelf.addChild(try frame.entity("\(tag)Frame",materials:[Market.material(frameColor,roughness:0.5,texture:ProceduralTexture.brushedMetal(base:frameColor))]))
        }
        let productModels = AssetCatalog.productsByAisle[tag] ?? AssetCatalog.productsByAisle["Pantry"]!
        for board in 0..<5 {
            let y = shelfModel == nil ? Float(0.25) + Float(board) * Float(0.4) : AssetCatalog.shelfBoardHeights[board]
            if shelfModel == nil {
                shelf.addChild(Market.box("\(tag)Board\(board)",[1.44,0.025,0.52],[0,y,0],UIColor(white:0.972,alpha:1)))
            }
            rails.box([1.44,0.035,0.015],at:[0,y,0.267])
            let price = Market.text("\(aisleTitle(tag))  ·  \(["$2.50", "$3.50", "$4.20", "$1.90", "$5.00"][board])*",width:1.2,height:0.028,size:0.024,color:.darkGray)
            price.position = [-0.60,y+0.014,0.278]; shelf.addChild(price)
            for column in 0..<7 {
                let type = (board*7+column) % 4
                let palettes: [[UIColor]] = [[.systemBlue,.systemGreen,.systemRed,.systemOrange],
                    [.systemYellow,.systemPurple,.systemIndigo,.systemTeal],[.systemRed,.systemOrange,.systemGreen],[.systemPink,.systemMint,.systemCyan]]
                let palette = palettes[type]; let color = palette[(board+column) % palette.count]
                let heights: [Float] = [0.220,0.155,0.115,0.095]
                let widths: [Float] = [0.055,0.115,0.085,0.090]
                let depths: [Float] = [0.055,0.075,0.085,0.035]
                let h = heights[type], w = widths[type], d = depths[type]
                var mesh = StoreMesh()
                if type == 0 {
                    mesh.cylinder(radius:w/Float(2),height:h*Float(0.8),at:[0,h*Float(0.4),0])
                    mesh.cylinder(radius:w*Float(0.28),height:h*Float(0.2),at:[0,h*Float(0.9),0])
                } else if type == 2 { mesh.cylinder(radius:w/Float(2),height:h,at:[0,h/Float(2),0]) }
                else { mesh.box([w,h,d],at:[0,h/Float(2),0]) }
                mesh.box([w*Float(0.8),h*Float(0.45),0.001],at:[0,h*Float(0.52),d/Float(2)+0.001],material:1)
                let name = "Product_\(tag)_\(board)_\(column)"
                let px = Float(-0.60) + Float(column)*Float(0.20)
                if let model = assets.instance(productModels[type], named:name) {
                    // Real models get small natural variations; picked items (row 0) are never missing.
                    let seed = (tag.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) &* 31 &+ board &* 7 &+ column
                    if board > 0 && jitter(seed) > 0.84 { continue }
                    model.position = [px + jitter(seed &+ 1) * 0.015, y+0.014, 0.08 + jitter(seed &+ 2) * 0.01]
                    model.orientation = simd_quatf(angle:degrees(4) * jitter(seed &+ 3),axis:[0,1,0])
                    products[name] = model; shelf.addChild(model)
                    continue
                }
                let label = color.blendedWithWhite()
                let labelText = packageName(tag: tag, type: type)
                let product = try mesh.entity(name,materials:[Market.material(color,roughness:0.4),Market.material(label,texture:ProceduralTexture.packageLabel(labelText, color:color))])
                product.position = [px,y+0.014,0.08]
                if column % 5 == 0 { product.orientation = simd_quatf(angle:Float(4)*Float.pi/Float(180),axis:[0,1,0]) }
                products[name] = product; originalColors[name] = color; shelf.addChild(product)
            }
        }
        shelf.addChild(try rails.entity("\(tag)PriceRails",materials:[Market.material(UIColor(white:0.94,alpha:1))]))
        world.addChild(shelf)
    }

    // MARK: - Checkout (Step 4 — no new grab, just the summary)

    private func buildCheckout() throws {
        let z: Float = -43
        let assets = StoreAssets.shared
        if assets.has(AssetCatalog.checkout) {
            for index in 0..<4 {
                let counter = assets.instance(AssetCatalog.checkout, named:"CheckoutCounter_\(index)")!
                counter.position = [Float(-2.4) + Float(index)*Float(1.8), 0, z]
                addGroundingShadow(to: counter); world.addChild(counter)
            }
        } else {
            var counters = StoreMesh(), belts = StoreMesh()
            for index in 0..<4 {
                let x = Float(-2.4) + Float(index)*Float(1.8)
                counters.box([1.8,0.95,0.65],at:[x,0.475,z])
                belts.box([1.6,0.02,0.42],at:[x,0.96,z])
            }
            let counterEntity = try counters.entity("CheckoutCounters",materials:[Market.material(UIColor(white:0.78,alpha:1))])
            addGroundingShadow(to: counterEntity); world.addChild(counterEntity)
            world.addChild(try belts.entity("ConveyorBelts",materials:[Market.material(UIColor(white:0.25,alpha:1))]))
        }
        for index in 0..<4 where !assets.has(AssetCatalog.checkout) {
            let x = Float(-2.4) + Float(index)*Float(1.8)
            // Terminals at the lane's left end: the centre lane's sat behind the END/FINISH buttons.
            world.addChild(Market.box("PaymentTerminal_\(index)",[0.14,0.07,0.19],[x-0.65,1.02,z+0.15],.darkGray))
        }
        var kiosks = StoreMesh()
        for index in 0..<2 {
            let x = Float(3.6) + Float(index)*Float(0.9)
            kiosks.box([0.6,1.1,0.5],at:[x,0.55,z])
            kiosks.box([0.35,0.22,0.03],at:[x,1.25,z+0.24])
        }
        world.addChild(try kiosks.entity("SelfCheckoutKiosks",materials:[Market.material(UIColor(white:0.60,alpha:1)),Market.material(UIColor(red:0.15,green:0.55,blue:0.85,alpha:1))]))
        world.addChild(makeShopper(position:[-2.4,0,z-1.2],name:"Cashier"))
        try buildAisleSign("CHECKOUT", x:0, z:z-2)
    }

    private func makeShopper(position: SIMD3<Float>, name: String) -> Entity {
        let root = Entity(); root.name = name; root.position = position
        let assets = StoreAssets.shared
        if let character = assets.instance(AssetCatalog.cashier) ?? assets.instance(AssetCatalog.shoppers[0]) {
            root.addChild(character); addGroundingShadow(to: root)
            playCharacterAnimation(AssetCatalog.idleAnimation, on: character)
            return root
        }
        let color = UIColor(red:0.55,green:0.55,blue:0.57,alpha:1)
        let body = ModelEntity(mesh:.generateBox(size:[0.35,1.3,0.35],cornerRadius:0.175),materials:[Market.material(color)])
        body.position = [0,0.75,0]; root.addChild(body)
        let head = ModelEntity(mesh:.generateSphere(radius:0.15),materials:[Market.material(color)])
        head.position = [0,1.55,0]; root.addChild(head)
        return root
    }

    // MARK: - NPCs (Stage 2)
    //
    // Each NPC's motion is driven from the existing 60Hz tick() timer with
    // sin()/clamped-ramp formulas keyed off its index in `shoppers` — the
    // same mechanism this file already used for the placeholder shoppers'
    // idle sway, rather than introducing RealityKit's AnimationResource API.

    private func makeNPC(position: SIMD3<Float>, name: String, outfit: UIColor, skin: UIColor) -> Entity {
        let root = Entity(); root.name = name; root.position = position
        // A Mixamo shopper when available (variants A/B/C in turn), else simple shapes.
        let variant = AssetCatalog.shoppers[shoppers.count % AssetCatalog.shoppers.count]
        if let character = StoreAssets.shared.instance(variant, named:"\(name)Character") {
            root.addChild(character); addGroundingShadow(to: root)
            return root
        }
        let torso = ModelEntity(mesh:.generateBox(size:[0.32,0.52,0.18],cornerRadius:0.06),materials:[Market.material(outfit)])
        torso.position = [0,1.02,0]; root.addChild(torso)
        let head = ModelEntity(mesh:.generateSphere(radius:0.115),materials:[Market.material(skin)])
        head.position = [0,1.42,0]; root.addChild(head)
        for side: Float in [-1,1] {
            let arm = ModelEntity(mesh:.generateCylinder(height:0.48,radius:0.042),materials:[Market.material(outfit)])
            arm.name = side < 0 ? "WalkingArmLeft" : "WalkingArmRight"
            arm.position = [side*0.20,0.98,0]; root.addChild(arm)
            let leg = ModelEntity(mesh:.generateCylinder(height:0.70,radius:0.048),materials:[Market.material(UIColor(red:0.15,green:0.15,blue:0.18,alpha:1))])
            leg.name = side < 0 ? "WalkingLegLeft" : "WalkingLegRight"
            leg.position = [side*0.09,0.40,0]; root.addChild(leg)
            let shoe = Market.box("Shoe",[0.10,0.08,0.18],[side*0.09,0.04,0.035],.darkGray)
            root.addChild(shoe)
        }
        return root
    }

    private func makeMiniTrolley() -> Entity {
        // A copy of the real cart when available, handle towards the shopper.
        if let cart = StoreAssets.shared.instance(AssetCatalog.cart, named:"ShopperCart") {
            let holder = Entity(); holder.name = "MiniTrolley"
            cart.scale = .init(repeating:0.9); cart.position = [0,0,0.45]
            cart.orientation = simd_quatf(angle:.pi,axis:[0,1,0])
            holder.addChild(cart); addGroundingShadow(to: holder)
            return holder
        }
        let root = Entity(); root.name = "MiniTrolley"
        var wire = StoreMesh()
        wire.box([0.3,0.02,0.02],at:[0,0.5,0.15]); wire.box([0.3,0.02,0.02],at:[0,0.5,-0.15])
        wire.box([0.02,0.5,0.02],at:[-0.15,0.25,0.15]); wire.box([0.02,0.5,0.02],at:[0.15,0.25,0.15])
        wire.box([0.02,0.5,0.02],at:[-0.15,0.25,-0.15]); wire.box([0.02,0.5,0.02],at:[0.15,0.25,-0.15])
        if let entity = try? wire.entity("MiniTrolleyWire",materials:[Market.material(UIColor(white:0.3,alpha:1))]) {
            root.addChild(entity)
        }
        return root
    }

    private func makeMiniBasket() -> Entity {
        if let basket = StoreAssets.shared.instance(AssetCatalog.basket, named:"MiniBasket") {
            basket.position.y -= 0.12
            return basket
        }
        let e = ModelEntity(mesh:.generateBox(size:[0.22,0.16,0.16],cornerRadius:0.02),materials:[Market.material(UIColor(white:0.25,alpha:1))])
        e.name = "MiniBasket"
        return e
    }

    /// Populates `shoppers` in a fixed order — tick() switches on index to
    /// give each one its own behaviour. Indices: 0 beverages walker,
    /// 1 household browser, 2 walking near the checkout, 3 at-checkout lean,
    /// 4 produce trolley-pusher, 5 staff restocking (no trolley/basket).
    private func buildNPCs() throws {
        let outfits: [UIColor] = [
            UIColor(red:0.12,green:0.18,blue:0.42,alpha:1),
            UIColor(red:0.52,green:0.52,blue:0.55,alpha:1),
            UIColor(red:0.72,green:0.15,blue:0.15,alpha:1),
            UIColor(red:0.82,green:0.72,blue:0.58,alpha:1),
            // Not black: the replica is the only shopper in a black top.
            UIColor(red:0.42,green:0.34,blue:0.55,alpha:1),
            UIColor(red:0.22,green:0.52,blue:0.28,alpha:1)
        ]
        let skins: [UIColor] = [
            UIColor(red:0.87,green:0.72,blue:0.58,alpha:1),
            UIColor(red:0.55,green:0.38,blue:0.28,alpha:1),
            UIColor(red:0.92,green:0.80,blue:0.68,alpha:1)
        ]

        // Spots come from StorePath.shoppers so the route keeps clear of them.
        func spot(_ index: Int) -> SIMD3<Float> {
            let point = StorePath.shoppers[index].spot
            return [point.x, 0, point.y]
        }
        let beveragesWalker = makeNPC(position:spot(0),name:"Shopper_Beverages",outfit:outfits[0],skin:skins[0])
        let trolley0 = makeMiniTrolley(); trolley0.position = [0,0,0.32]; beveragesWalker.addChild(trolley0)
        world.addChild(beveragesWalker); shoppers.append(beveragesWalker)

        let householdBrowser = makeNPC(position:spot(1),name:"Shopper_Snacks",outfit:outfits[1],skin:skins[1])
        let basket1 = makeMiniBasket(); basket1.position = [0.22,0.75,0]; householdBrowser.addChild(basket1)
        world.addChild(householdBrowser); shoppers.append(householdBrowser)

        let checkoutWalker = makeNPC(position:spot(2),name:"Shopper_Checkout",outfit:outfits[2],skin:skins[2])
        let trolley2 = makeMiniTrolley(); trolley2.position = [0,0,0.32]; checkoutWalker.addChild(trolley2)
        world.addChild(checkoutWalker); shoppers.append(checkoutWalker)

        let atCheckout = makeNPC(position:spot(3),name:"Shopper_AtCheckout",outfit:outfits[3],skin:skins[2])
        world.addChild(atCheckout); shoppers.append(atCheckout)

        let produceWalker = makeNPC(position:spot(4),name:"Shopper_Produce",outfit:outfits[4],skin:skins[0])
        let trolley4 = makeMiniTrolley(); trolley4.position = [0,0,0.32]; produceWalker.addChild(trolley4)
        world.addChild(produceWalker); shoppers.append(produceWalker)

        let staff = makeNPC(position:spot(5),name:"Staff_Restocking",outfit:outfits[5],skin:skins[1])
        world.addChild(staff); shoppers.append(staff)
    }

    // MARK: - The participant's cart

    /// The realistic cart model when available, otherwise the wire placeholder.
    /// Its handle position, basket floor and wheels are recorded for pushing,
    /// highlighting and placing picked items.
    private func buildCart() throws {
        cart.name = "ParticipantCart"
        if let model = StoreAssets.shared.instance(AssetCatalog.cart, named:"CartModel") {
            cart.addChild(model)
            cartHandleLocal = AssetCatalog.cartHandle
            cartHandleHalfWidth = AssetCatalog.cartHandleHalfWidth
            cartBasket.position = AssetCatalog.cartBasketFloor
            // Only wheels whose pivot is at their centre can spin in place.
            func collectWheels(_ entity: Entity) {
                if entity.name.lowercased().contains("wheel"),
                   simd_length(entity.visualBounds(relativeTo:entity).center) < 0.02 {
                    cartWheels.append((entity, entity.orientation))
                }
                for child in entity.children { collectWheels(child) }
            }
            collectWheels(model)
        } else {
            try buildPlaceholderCart()
            cartHandleLocal = [0, 1.05, 0.21]
            cartHandleHalfWidth = 0.27
            cartBasket.position = [0, 0.63, 0]
        }
        cartBasket.name = "CartBasket"
        cart.addChild(cartBasket)
        // Soft green bar over the handle: faint when a hand is near, brighter when gripped.
        cartHighlight = ModelEntity(mesh:.generateBox(size:[cartHandleHalfWidth*2+0.04,0.045,0.045],cornerRadius:0.022),
                                    materials:[UnlitMaterial(color:Market.green)])
        cartHighlight.name = "CartHandleHighlight"
        cartHighlight.position = cartHandleLocal
        cartHighlight.isEnabled = false
        cart.addChild(cartHighlight)
        addGroundingShadow(to: cart)
    }

    private func updateCartHighlight(_ contact: CartPushController.Contact) {
        let opacity: Float = contact == .gripping ? 0.65 : (contact == .near ? 0.25 : 0)
        cartHighlight.isEnabled = opacity > 0
        var material = UnlitMaterial(color:Market.green)
        material.blending = .transparent(opacity:.init(floatLiteral:opacity))
        cartHighlight.model?.materials = [material]
    }

    private func buildPlaceholderCart() throws {
        let trolley = cart
        var wire = StoreMesh()
        let w: Float = 0.52, d: Float = 0.34, bottom: Float = 0.62, top: Float = 1
        for y in [bottom,top] {
            for z in [-d/Float(2),d/Float(2)] { wire.box([w,0.010,0.010],at:[0,y,z]) }
            for x in [-w/Float(2),w/Float(2)] { wire.box([0.010,0.010,d],at:[x,y,0]) }
        }
        for x in [-w/Float(2),w/Float(2)] {
            for z in [-d/Float(2),d/Float(2)] {
                wire.box([0.010,0.38,0.010],at:[x,0.81,z])
                wire.box([0.014,0.54,0.014],at:[x,0.35,z])
            }
        }
        for level in 1...3 {
            let y = bottom + Float(level)*Float(0.095)
            for z in [-d/Float(2),d/Float(2)] { wire.box([w,0.006,0.006],at:[0,y,z]) }
            for x in [-w/Float(2),w/Float(2)] { wire.box([0.006,0.006,d],at:[x,y,0]) }
        }
        for index in 0..<7 {
            let x = Float(-0.24) + Float(index)*Float(0.08)
            wire.box([0.006,0.006,d],at:[x,bottom,0])
        }
        let trolleyFrameColor = UIColor(red:0.65,green:0.66,blue:0.68,alpha:1)
        let frameFinish = Market.material(trolleyFrameColor,roughness:0.5,texture:ProceduralTexture.brushedMetal(base:trolleyFrameColor,streaks:24))
        trolley.addChild(try wire.entity("ChromeBasketFrame",materials:[frameFinish]))
        let handleFinish = Market.material(UIColor(red:0.45,green:0.45,blue:0.48,alpha:1),metallic:true,roughness:0.35)
        let handle = ModelEntity(mesh:.generateCylinder(height:0.54,radius:0.012),materials:[handleFinish])
        handle.position = [0,1.05,0.21]; handle.orientation = simd_quatf(angle:Float.pi/Float(2),axis:[0,0,1])
        handle.name = "TrolleyHandle"
        trolley.addChild(handle)
        for x: Float in [-0.23,0.23] {
            let grip = ModelEntity(mesh:.generateCylinder(height:0.08,radius:0.016),materials:[Market.material(.darkGray)])
            grip.position = [x,1.05,0.21]; grip.orientation = handle.orientation; trolley.addChild(grip)
        }
        for x: Float in [-0.24,0.24] {
            for z: Float in [-0.15,0.15] {
                let wheel = ModelEntity(mesh:.generateCylinder(height:0.025,radius:0.06),materials:[Market.material(UIColor(white:0.25,alpha:1))])
                wheel.position = [x,0.06,z]; wheel.orientation = simd_quatf(angle:Float.pi/Float(2),axis:[0,0,1]); trolley.addChild(wheel)
                cartWheels.append((wheel, wheel.orientation))
            }
        }
    }

    /// Keeps the cart handle at seated hand height in front of the participant.
    /// The cart is scaled evenly (never squashed) so its wheels stay on the floor,
    /// unless SeatedLayout.cartKeepsRealSize is on.
    private func positionCart() {
        var drop = SeatedLayout.cartHandleDropBelowEye, forward = SeatedLayout.cartHandleForwardFromEye
        #if DEBUG
        // The simulator's camera can't look down at seated hand height, so this
        // raises the cart into its view for checking where picked items land.
        if ProcessInfo.processInfo.arguments.contains("--preview-cart-in-view") { drop = 0.30; forward = 0.95 }
        #endif
        let handleHeight = viewerEye.y - drop
        let scale = SeatedLayout.cartKeepsRealSize ? 1 : max(0.4, handleHeight / cartHandleLocal.y)
        cart.scale = SIMD3<Float>(repeating:scale)
        let handle = SIMD3<Float>(viewerEye.x, handleHeight, viewerEye.z - forward)
        cart.position = handle - cartHandleLocal * scale
        if let cartHint {
            cartHint.position = handle + [0, 0.10, -0.12]
            cartHint.orientation = facing(from: cartHint.position)
        }
    }

    // MARK: - Replica avatar

    /// The participant's replica. A Mixamo character (walk / idle / reach
    /// animations) when available; otherwise the simple-shape figure with hip
    /// and shoulder pivots so it can walk and reach to a shelf.
    private func buildReplica() {
        replica.name = "Replica"
        if let character = StoreAssets.shared.instance(AssetCatalog.replica, named:"ReplicaCharacter") {
            // Characters face +Z; the replica's walking direction is −Z.
            character.orientation = simd_quatf(angle:.pi,axis:[0,1,0])
            replica.addChild(character)
            replicaCharacter = character
            addGroundingShadow(to: replica)
            world.addChild(replica)
            return
        }
        let outfit = UIColor(red:0.18,green:0.18,blue:0.20,alpha:1)
        let skin = UIColor(red:0.87,green:0.72,blue:0.58,alpha:1)
        let trousers = UIColor(red:0.15,green:0.15,blue:0.18,alpha:1)
        replicaUpper.name = "ReplicaUpperBody"
        replica.addChild(replicaUpper)
        let torso = ModelEntity(mesh:.generateBox(size:[0.32,0.52,0.18],cornerRadius:0.06),materials:[Market.material(outfit)])
        torso.position = [0,1.02,0]; replicaUpper.addChild(torso)
        let head = ModelEntity(mesh:.generateSphere(radius:0.115),materials:[Market.material(skin)])
        head.position = [0,1.42,0]; replicaUpper.addChild(head)
        replicaArms = []
        for side: Float in [-1,1] {
            let shoulder = Entity(); shoulder.name = side < 0 ? "ReplicaArmLeft" : "ReplicaArmRight"
            shoulder.position = [side*0.20,1.22,0]
            let arm = ModelEntity(mesh:.generateCylinder(height:0.44,radius:0.042),materials:[Market.material(outfit)])
            arm.position = [0,-0.22,0]; shoulder.addChild(arm)
            let hand = ModelEntity(mesh:.generateSphere(radius:0.045),materials:[Market.material(skin)])
            hand.name = side < 0 ? "ReplicaHandLeft" : "ReplicaHandRight"
            hand.position = [0,-0.47,0]; shoulder.addChild(hand)
            shoulder.orientation = simd_quatf(angle:restingArmAngle,axis:[1,0,0])
            replicaUpper.addChild(shoulder); replicaArms.append(shoulder)
        }
        replicaLegs = []
        for side: Float in [-1,1] {
            let hip = Entity(); hip.name = side < 0 ? "ReplicaLegLeft" : "ReplicaLegRight"
            hip.position = [side*0.09,0.75,0]
            let leg = ModelEntity(mesh:.generateCylinder(height:0.70,radius:0.048),materials:[Market.material(trousers)])
            leg.position = [0,-0.35,0]; hip.addChild(leg)
            hip.addChild(Market.box("Shoe",[0.10,0.08,0.18],[0,-0.71,-0.035],.darkGray))
            replica.addChild(hip); replicaLegs.append(hip)
        }
        addGroundingShadow(to: replica)
        world.addChild(replica)
    }

    /// Plays a looping Mixamo animation (from Store/Anim_*.usdz) on a character.
    private func playCharacterAnimation(_ name: String, on character: Entity, loop: Bool = true) {
        guard let animation = StoreAssets.shared.animations[name] ?? character.availableAnimations.first else { return }
        // Animations target the loaded file's own root, inside the fitted holder.
        let target = character.children.first?.children.first ?? character
        target.playAnimation(loop ? animation.repeat() : animation, transitionDuration:0.3, startsPaused:false)
    }

    /// Where the replica's right hand is, in store coordinates.
    private func replicaHandPosition() -> SIMD3<Float> {
        if let hand = replica.findEntity(named:"ReplicaHandRight") { return hand.position(relativeTo:world) }
        return replica.convert(position:[0.22,1.05,-0.40],to:world)
    }

    /// Places the replica and moves the world so the participant sees the scene
    /// from the view pose. Height never changes and the horizon stays level.
    private func applyMotion() {
        let viewer = motion.viewer
        let turn = simd_quatf(angle:-viewer.yaw,axis:[0,1,0])
        world.orientation = turn
        world.position = -turn.act(SIMD3<Float>(viewer.position.x,0,viewer.position.y))
        replica.position = [motion.replica.position.x,0,motion.replica.position.y]
        replica.orientation = simd_quatf(angle:motion.replica.yaw,axis:[0,1,0])
    }

    /// Walk while moving, idle while waiting, reach while picking. Simple-shape
    /// figure: legs and arms swing and the body bobs only while it moves.
    private func animateReplica(_ dt: Float) {
        if let character = replicaCharacter {
            let moving = motion.replicaSpeed > 0.05 || motion.replicaIsTurning
            let wanted = rightArmReach > 0.01 ? AssetCatalog.reachAnimation : (moving ? AssetCatalog.walkAnimation : AssetCatalog.idleAnimation)
            if wanted != replicaAnimation {
                replicaAnimation = wanted
                playCharacterAnimation(wanted, on: character, loop: wanted != AssetCatalog.reachAnimation)
            }
            return
        }
        let walking = min(Float(1), motion.replicaSpeed / SeatedLayout.replicaWalkSpeed)
        let target = max(walking, motion.replicaIsTurning ? 0.5 : 0)
        strideAmount += (target - strideAmount) * min(Float(1), dt * 8)
        if strideAmount > 0.01 { walkCycle += dt * Float(2) * .pi * 1.7 }
        let swing = sin(walkCycle) * strideAmount
        for (index, hip) in replicaLegs.enumerated() {
            hip.orientation = simd_quatf(angle:swing * degrees(24) * (index == 0 ? 1 : -1),axis:[1,0,0])
        }
        replicaUpper.position.y = abs(sin(walkCycle)) * 0.012 * strideAmount
        for (index, shoulder) in replicaArms.enumerated() {
            let reach = index == 1 ? rightArmReach : 0
            let base = restingArmAngle + (reachingArmAngle - restingArmAngle) * reach
            // Arms swing opposite to the legs.
            shoulder.orientation = simd_quatf(angle:base - swing * degrees(18) * (index == 0 ? 1 : -1) * (1 - reach),axis:[1,0,0])
        }
    }

    /// Spins the cart's wheels with the participant's speed.
    private func spinCartWheels(_ dt: Float) {
        guard motion.viewerSpeed > 0.001 else { return }
        wheelAngle += motion.viewerSpeed * dt / (0.06 * max(cart.scale.x, 0.1))
        let spin = simd_quatf(angle:-wheelAngle,axis:[1,0,0])
        for wheel in cartWheels { wheel.entity.orientation = spin * wheel.rest }
    }

    // MARK: - Comfort vignette (Section 3)
    //
    // Four dark bars framing the edges of vision, head-anchored so they stay
    // centred on the participant's actual gaze rather than fixed in world
    // space. Faded in only while the automatic walk is moving the scene —
    // the standard VR-comfort mitigation for vection (perceived self-motion
    // without physical motion), independent of who/what is driving that
    // motion.

    private func buildVignette() {
        let anchor = AnchorEntity(.head)
        anchor.name = "ComfortVignetteAnchor"
        let z: Float = -0.5
        func segment(_ size: SIMD3<Float>, _ position: SIMD3<Float>) -> ModelEntity {
            var material = Market.material(UIColor(white:0.02,alpha:1))
            material.blending = .transparent(opacity:.init(floatLiteral:0))
            let e = ModelEntity(mesh:.generateBox(size:size), materials:[material])
            e.position = position
            return e
        }
        anchor.addChild(segment([1.3,0.32,0.01],[0,0.46,z]))
        anchor.addChild(segment([1.3,0.32,0.01],[0,-0.46,z]))
        anchor.addChild(segment([0.32,1.0,0.01],[-0.58,0,z]))
        anchor.addChild(segment([0.32,1.0,0.01],[0.58,0,z]))
        vignette.addChild(anchor)
    }

    private func updateVignetteOpacity(_ opacity: Float) {
        guard let anchor = vignette.children.first else { return }
        for case let segment as ModelEntity in anchor.children {
            var material = Market.material(UIColor(white:0.02,alpha:1))
            material.blending = .transparent(opacity:.init(floatLiteral:opacity))
            segment.model?.materials = [material]
        }
    }

    /// Full-view black-out for the `.fade` turn style.
    private func buildFadeCover() {
        let anchor = AnchorEntity(.head)
        anchor.name = "FadeCoverAnchor"
        var material = UnlitMaterial(color:.black)
        material.blending = .transparent(opacity:.init(floatLiteral:0))
        let cover = ModelEntity(mesh:.generateBox(size:[3,3,0.01]),materials:[material])
        cover.name = "FadeCover"; cover.position = [0,0,-0.3]
        anchor.addChild(cover)
        fadeCover.addChild(anchor)
        fadeCover.isEnabled = false
    }

    private func updateFadeCover(_ opacity: Float) {
        guard let cover = fadeCover.findEntity(named:"FadeCover") as? ModelEntity else { return }
        fadeCover.isEnabled = opacity > 0.001
        var material = UnlitMaterial(color:.black)
        material.blending = .transparent(opacity:.init(floatLiteral:opacity))
        cover.model?.materials = [material]
    }

    // MARK: - Seated placement

    /// Turns the store to the participant's facing direction (first call only)
    /// and puts the panel and buttons straight ahead, just below eye level.
    /// Called once at start and again on arrival at each stop; it never runs
    /// per frame, so the panel stays still while being read.
    private func placeForSeatedViewer(initial: Bool) async {
        let head = await tracking.headTransform(timeout: initial ? SeatedLayout.headTrackingTimeout : SeatedLayout.restopTrackingTimeout)
        // A missed reading at a later stop keeps the existing placement; only the
        // first placement may fall back to the seated default.
        if head == nil && !initial { return }
        var eye = SIMD3<Float>(0, SeatedLayout.fallbackEyeHeight, 0)
        var yaw: Float = 0
        if let head {
            eye = SIMD3<Float>(head.columns.3.x, head.columns.3.y, head.columns.3.z)
            let forward = SIMD3<Float>(-head.columns.2.x, 0, -head.columns.2.z)
            if simd_length(forward) > 0.01 { yaw = atan2(-forward.x, -forward.z) }
        } else {
            print("[Scenario] Head tracking unavailable — using seated fallback eye height \(SeatedLayout.fallbackEyeHeight) m")
        }
        eye.y = min(max(eye.y, SeatedLayout.eyeHeightRange.lowerBound), SeatedLayout.eyeHeightRange.upperBound)
        if initial {
            rig.position = [eye.x, 0, eye.z]
            rig.orientation = simd_quatf(angle: yaw, axis: [0,1,0])
        }
        let eyeInRig = rig.convert(position: eye, from: nil)
        guard initial || simd_distance(eyeInRig, viewerEye) > SeatedLayout.replaceThreshold else { return }
        viewerEye = eyeInRig
        if head != nil {
            print("[Scenario] Seated layout from head tracking: eye height \(eye.y) m")
        }
        bodyRig.position = [eyeInRig.x, 0, eyeInRig.z]
        bodyRig.scale = SIMD3<Float>(repeating: eyeInRig.y / authoredEye)
        positionOverlay()
        positionCart()
    }

    private func positionOverlay() {
        guard let overlay else { return }
        let metresPerPoint = 1 / SeatedLayout.pointsPerMetre
        let drop = SeatedLayout.controlsDropDegrees * Float.pi / 180
        let controlsCentre = viewerEye + SeatedLayout.overlayDistance * SIMD3<Float>(0, -sin(drop), -cos(drop))
        // The attachment's origin is its centre; the buttons sit at its bottom.
        let lift = Float(SeatedLayout.overlayHeight - SeatedLayout.controlsHeight) / 2 * metresPerPoint
        // Face the eye from roughly the panel's centre so the text is seen square-on.
        let firstGuess = facing(from: controlsCentre)
        let panelCentre = controlsCentre + firstGuess.act([0,1,0]) * lift * 1.6
        let rotation = facing(from: panelCentre)
        overlay.orientation = rotation
        overlay.position = controlsCentre + rotation.act([0,1,0]) * lift
        #if DEBUG
        print("[Scenario] Overlay placed: eye \(viewerEye), overlay \(overlay.position), bounds \(overlay.visualBounds(relativeTo: overlay).extents)")
        #endif
    }

    /// Yaw then pitch only (no roll), so the panel's +Z faces the eye and stays level.
    private func facing(from position: SIMD3<Float>) -> simd_quatf {
        let toEye = simd_normalize(viewerEye - position)
        let yaw = simd_quatf(angle: atan2(toEye.x, toEye.z), axis: [0,1,0])
        let pitch = simd_quatf(angle: -asin(toEye.y), axis: [1,0,0])
        return yaw * pitch
    }

    // MARK: - Sequencing and lifecycle

    /// Intro card, then the replica sets off for the first stop while the
    /// on-device model works out all five stops in the background.
    private func runIntro() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-fade") { motion.turnStyle = .fade }
        if ProcessInfo.processInfo.arguments.contains("--preview-stop") {
            motion.place(at: StorePath.stops[0]); applyMotion()
            generate(); arrive(at: 0); return
        }
        #endif
        actionTask?.cancel()
        actionTask = Task { @MainActor in
            state = .intro
            titleCard.children.removeAll()
            let backing = ModelEntity(mesh:.generateBox(size:[1.42,0.34,0.01],cornerRadius:0.02),materials:[UnlitMaterial(color:Market.green)])
            backing.position = [0,-0.05,0]; titleCard.addChild(backing)
            let title = Market.text("GROCERY SHOPPING · YOUR DIGITAL REPLICA",width:1.3,height:0.08,size:0.045,color:.white,bold:true)
            title.position = [-0.65,0.08,0.01]; titleCard.addChild(title)
            let intro = Market.text("Your replica will shop as you, using only your uploaded purchasing and economic data. It explains each choice. Press END at any time to stop.",width:1.3,height:0.12,size:0.026,color:.white)
            intro.position = [-0.65,-0.04,0.01]; titleCard.addChild(intro)
            titleCard.scale = .init(repeating:0.001)
            titleCard.move(to:Transform(scale:.one,translation:titleCard.position),relativeTo:titleCard.parent,duration:0.4,timingFunction:.easeOut)
            generate()
            do {
                // Long enough to read the intro card before the replica sets off.
                try await Task.sleep(for:.milliseconds(4500))
                titleCard.move(to:Transform(scale:.init(repeating:0.001),translation:titleCard.position),relativeTo:titleCard.parent,duration:0.3,timingFunction:.easeIn)
                try Task.checkCancellation()
                beginLeg(to: 0)
            } catch { }
        }
    }

    private func generate() {
        generationTask?.cancel()
        print("[Scenario] Generation start")
        generationTask = Task { @MainActor in
            guard let profile = appState.persona else { setupError = "Generate a profile before entering the supermarket."; return }
            let result = await ScenarioStep.generate(profile:profile)
            print("[Scenario] Generated \(result.count) steps, first: \(result.first?.title ?? "none") — \(result.first?.reasoning.prefix(80) ?? "")")
            guard !Task.isCancelled, revision == appState.dataRevision else { return }
            steps = result
        }
    }

    /// Hands when they can be used, otherwise automatic movement. Logged for
    /// the study records.
    private func chooseControlMode() async {
        if SeatedLayout.cartControl == .auto {
            controlMode = .auto
            print("[Scenario] Cart control mode: auto (researcher setting)")
            return
        }
        let result = await handInput.start()
        controlMode = result.running ? .hands : .auto
        print("[Scenario] Cart control mode: \(controlMode.rawValue) (\(result.reason))")
    }

    /// The participant (or researcher) chose "Move automatically".
    private func switchToAutoMove() {
        guard controlMode == .hands else { return }
        controlMode = .auto
        offerAutoMove = false
        handInput.stop()
        print("[Scenario] Cart control mode: auto (switched with “Move automatically” after \(Int(SeatedLayout.autoMoveOfferSeconds)) s without movement)")
    }

    /// A button press never turns into a grip on the cart.
    private func pauseGripAfterButton() {
        pushController.release(until: Date.timeIntervalSinceReferenceDate + SeatedLayout.buttonPressGripPause)
    }

    private func endControlTapped() {
        print("[Scenario] END tapped")
        pauseGripAfterButton()
        close(completed:true)
    }

    private func nextControlTapped() {
        pauseGripAfterButton()
        print("[Scenario] NEXT tapped — state: \(state), panel ready: \(panelContent != nil), pickup: \(pickupInProgress)")
        guard case .atStop(let current) = state, panelContent != nil, !pickupInProgress else {
            print("[Scenario] NEXT ignored while preparing or walking")
            return
        }
        if current == StorePath.stops.count - 1 {
            print("[Scenario] FINISH tapped — completing Grocery Shopping")
            close(completed:true)
        } else {
            beginLeg(to: current + 1)
        }
    }

    /// The replica walks the next leg of StorePath; tick() advances it and
    /// calls arrive(at:) once both the replica and the view have settled.
    private func beginLeg(to next: Int) {
        guard StorePath.stops.indices.contains(next) else { return }
        actionTask?.cancel()
        restoreHighlights()
        panelContent = nil
        step = next
        motion.begin(StorePath.stops[next])
        lastMovementTime = Date.timeIntervalSinceReferenceDate
        offerAutoMove = false
        state = .walking(next)
        print("[Scenario] Replica walking to stop \(next + 1): \(StorePath.stops[next].name)")
        #if DEBUG
        debugEndWhileWalking(leg: next)
        #endif
    }

    /// At the stand: wait for the model if needed, pick the items into the
    /// trolley, then show the explanation panel.
    private func arrive(at index: Int) {
        state = .atStop(index)
        print("[Scenario] Arrived at stop \(index + 1)")
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let flag = arguments.firstIndex(of:"--preview-end-loading"), arguments.indices.contains(flag+1), Int(arguments[flag+1]) == index {
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(300))
                print("[Scenario] Debug END while the stop is loading")
                endControlTapped()
            }
        }
        #endif
        actionTask?.cancel()
        actionTask = Task { @MainActor in
            do {
                pickupInProgress = true
                defer { pickupInProgress = false }
                await placeForSeatedViewer(initial: false)
                while steps.isEmpty { try await Task.sleep(for:.milliseconds(100)) }
                try Task.checkCancellation()
                guard steps.indices.contains(index) else { return }
                setHighlight(step:index,on:true)
                if steps[index].isCheckout {
                    // Checkout: the items go from the cart onto the belt, then glow.
                    try await moveItemsToBelt()
                    for tick in 0..<60 {
                        setAllHighlightStrength(sin(Float(tick)/Float(59)*Float.pi))
                        try await Task.sleep(for:.milliseconds(32))
                    }
                    setAllHighlightStrength(0)
                } else {
                    try await replicaPick(step:index)
                }
                try Task.checkCancellation()
                panelContent = GroceryPanelContent(step: steps[index], stepIndex: index, stepCount: steps.count)
            } catch { }
            #if DEBUG
            debugAutoAdvance(from: index)
            #endif
        }
    }

    #if DEBUG
    /// The visionOS simulator cannot pinch attachment buttons, so these launch
    /// arguments press them: `--preview-autoplay` taps NEXT/FINISH at every
    /// stop; `--preview-end-at N` taps END once the panel shows at zero-based
    /// stop N; `--preview-end-walking N` taps END 4 s into the walk to stop N.
    private func debugAutoAdvance(from current: Int) {
        let arguments = ProcessInfo.processInfo.arguments
        let endAt = arguments.firstIndex(of: "--preview-end-at").flatMap { arguments.indices.contains($0+1) ? Int(arguments[$0+1]) : nil }
        let endWalking = arguments.firstIndex(of: "--preview-end-walking").flatMap { arguments.indices.contains($0+1) ? Int(arguments[$0+1]) : nil }
        guard arguments.contains("--preview-autoplay") || endAt != nil || endWalking != nil else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            guard state == .atStop(current) else { return }
            if endAt == current { endControlTapped() } else { nextControlTapped() }
        }
    }

    private func debugEndWhileWalking(leg: Int) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--preview-end-walking"), arguments.indices.contains(index+1),
              Int(arguments[index+1]) == leg else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard state == .walking(leg) else { return }
            print("[Scenario] Debug END while walking")
            endControlTapped()
        }
    }
    #endif

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval:0.016,repeats:true) { _ in
            Task { @MainActor in tick() }
        }
    }

    private func tick() {
        let now = Date.timeIntervalSinceReferenceDate
        let dt = Float(min(0.05,max(0.001,lastTick == 0 ? 0.016 : now-lastTick)))
        lastTick = now
        clockTime += dt
        var walkingLeg: Int?
        if case .walking(let leg) = state { walkingLeg = leg }
        if controlMode == .hands {
            let handle = (cart.convert(position:cartHandleLocal - [cartHandleHalfWidth,0,0],to:nil),
                          cart.convert(position:cartHandleLocal + [cartHandleHalfWidth,0,0],to:nil))
            let forward = simd_normalize(rig.convert(direction:[0,0,-1],to:nil))
            pushController.update(hands: handInput.latestHands(), handle: handle, forward: forward,
                                  movementAllowed: walkingLeg != nil && !motion.isFinished, dt: dt, now: now)
            updateCartHighlight(pushController.contact)
        } else if cartHighlight.isEnabled {
            updateCartHighlight(.none)
        }
        if let leg = walkingLeg {
            motion.step(dt, viewerSpeedCommand: controlMode == .hands ? pushController.speed : nil)
            if motion.viewerSpeed > 0.05 {
                lastMovementTime = now
                if controlMode == .hands && !hasPushedOnce { hasPushedOnce = true; print("[Scenario] First successful push") }
            } else if controlMode == .hands && !offerAutoMove && now - lastMovementTime > SeatedLayout.autoMoveOfferSeconds {
                offerAutoMove = true
            }
            if motion.isFinished { arrive(at: leg) }
        }
        applyMotion()
        spinCartWheels(dt)
        animateReplica(dt)
        updateFadeCover(motion.fadeOpacity)
        animateShoppers()
        // Golden outlines breathe between ~1.06x and ~1.10x over ~0.9s.
        for name in outlineNames {
            guard let outline = world.findEntity(named:name) else { continue }
            outline.scale = SIMD3<Float>(repeating: Float(1.08)+Float(0.02)*sin(clockTime*Float(2)*Float.pi/Float(0.9)))
        }
        let vignetteTarget: Float = motion.viewerIsMoving ? 0.35 : 0
        vignetteOpacity += (vignetteTarget-vignetteOpacity) * Float(0.08)
        updateVignetteOpacity(vignetteOpacity)
    }

    /// Background shoppers keep to the boxes listed in StorePath.shoppers.
    /// Order matches buildNPCs(): 0 beverages walker, 1 household browser,
    /// 2 walking near the checkout, 3 at-checkout lean, 4 produce
    /// trolley-pusher, 5 staff restocking. Walkers step aside from the replica.
    private func animateShoppers() {
        let reactionRadius: Float = 2.5
        let replicaSpot = FloorPoint(replica.position.x, replica.position.z)
        for (index,shopper) in shoppers.enumerated() where StorePath.shoppers.indices.contains(index) {
            let spot = StorePath.shoppers[index].spot
            var xOffset: Float = 0
            switch index {
            case 0:
                let sway = sin(clockTime*Float(2)*Float.pi/Float(4))
                shopper.position.z = spot.y + sway*Float(2)
                shopper.orientation = simd_quatf(angle:sway*Float(6)*Float.pi/Float(180),axis:[0,1,0])
            case 1:
                xOffset = sin(clockTime*Float(2)*Float.pi/Float(2.5))*Float(0.02)
            case 2:
                shopper.position.z = spot.y + sin(clockTime * 0.25) * 2
            case 3:
                shopper.position.y = sin(clockTime*Float(2)*Float.pi/Float(3))*Float(0.03)
            case 4:
                shopper.position.z = spot.y + sin(clockTime * 0.35) * 1.0
            case 5:
                let bend = max(Float(0),sin(clockTime*Float(2)*Float.pi/Float(2.2)))
                shopper.orientation = simd_quatf(angle:bend*Float(0.35),axis:[1,0,0])
            default: break
            }
            let distance = simd_distance(FloorPoint(shopper.position.x, shopper.position.z), replicaSpot)
            let proximity = max(Float(0), Float(1) - distance/reactionRadius)
            if [0,2,4].contains(index) {
                for (name, sign): (String, Float) in [("WalkingArmLeft",1),("WalkingArmRight",-1),("WalkingLegLeft",-1),("WalkingLegRight",1)] {
                    shopper.findEntity(named:name)?.orientation = simd_quatf(angle:sin(clockTime*3.5)*0.18*sign*(1-proximity),axis:[1,0,0])
                }
                let sidestep = proximity * Float(0.35) * (spot.x < 0 ? Float(-1) : Float(1))
                shopper.position.x = spot.x + sidestep
            } else if index == 5 {
                // Staff pauses restocking rather than sidestepping.
                if proximity > Float(0.3) { shopper.orientation = simd_quatf(angle:0,axis:[1,0,0]) }
            } else {
                shopper.position.x = spot.x + xOffset
            }
        }
    }

    /// The replica reaches to the shelf, takes the chosen items, and they arc
    /// from its hand into the participant's cart, where they stay.
    private func replicaPick(step: Int) async throws {
        for frame in 0...15 {
            rightArmReach = Float(frame)/15
            try await Task.sleep(for:.milliseconds(33))
        }
        guard steps.indices.contains(step) else { return }
        let selected = steps[step].choices.compactMap { choice -> (GroceryChoice, Entity)? in
            guard let product = products[choice.entityName] else { return nil }
            return (choice, product)
        }
        var picked: [Entity] = []
        for (index, pair) in selected.enumerated() {
            let (choice, source) = pair
            collectedNames.insert(choice.entityName)
            let item = source.clone(recursive:true)
            item.name = "BasketProduct_\(step)_\(index)"
            world.addChild(item)
            item.setTransformMatrix(source.transformMatrix(relativeTo:world), relativeTo:world)
            source.move(to:Transform(scale:.init(repeating:0.001),rotation:source.orientation,translation:source.position),relativeTo:source.parent,duration:0.2,timingFunction:.easeIn)
            item.move(to:Transform(scale:item.scale(relativeTo:world),rotation:item.orientation(relativeTo:world),translation:replicaHandPosition() + [Float(index)*0.06,0,0]),
                      relativeTo:world,duration:0.45,timingFunction:.easeInOut)
            picked.append(item)
        }
        try await Task.sleep(for:.milliseconds(500))
        for frame in 0...8 {
            rightArmReach = 1 - Float(frame)/8 * 0.4
            try await Task.sleep(for:.milliseconds(33))
        }
        for item in picked {
            try await arc(item, to: nextCartSlot(for: item), scale: cart.scale.x, duration: 0.9)
            item.setParent(cartBasket, preservingWorldTransform:true)
            collectedItems.append(item)
        }
        for frame in 0...10 {
            rightArmReach = 0.6 * (1 - Float(frame)/10)
            try await Task.sleep(for:.milliseconds(33))
        }
        rightArmReach = 0
    }

    /// Store-space point for the next item in the cart: a 3 × 2 grid on the
    /// basket floor, stacking in layers, raised so the item's base sits on it.
    private func nextCartSlot(for item: Entity) -> SIMD3<Float> {
        let slot = collectedItems.count
        let local = SIMD3<Float>(Float(slot % 3 - 1) * 0.13, Float(slot / 6) * 0.10, Float((slot / 3) % 2) * 0.12 - 0.06)
        let lift = -item.visualBounds(relativeTo:item).min.y * cart.scale.x
        return cartBasket.convert(position:local, to:world) + [0, lift, 0]
    }

    /// A short smooth arc in store space (the store is still while it runs).
    private func arc(_ item: Entity, to target: SIMD3<Float>, scale finalScale: Float, height: Float = 0.35, duration: Double) async throws {
        let start = item.position(relativeTo:world)
        let startScale = item.scale(relativeTo:world).x
        let frames = max(1, Int(duration / 0.016))
        for frame in 1...frames {
            let t = Float(frame) / Float(frames)
            let eased = t * t * (3 - 2 * t)
            item.setPosition(start + (target - start) * eased + [0, height * sin(.pi * t), 0], relativeTo:world)
            item.setScale(SIMD3<Float>(repeating: startScale + (finalScale - startScale) * eased), relativeTo:world)
            try await Task.sleep(for:.milliseconds(16))
        }
    }

    /// Checkout: the replica unloads the cart onto the belt of the lane in front of it.
    private func moveItemsToBelt() async throws {
        let beltTop: Float = StoreAssets.shared.has(AssetCatalog.checkout) ? 0.95 : 0.97
        for (index, item) in collectedItems.enumerated() {
            rightArmReach = 0.7
            item.setParent(world, preservingWorldTransform:true)
            let lift = -item.visualBounds(relativeTo:item).min.y
            try await arc(item, to: [0.55 + Float(index) * 0.14, beltTop + lift, -43.0], scale: 1, height: 0.3, duration: 0.6)
            rightArmReach = 0
            try await Task.sleep(for:.milliseconds(80))
        }
    }

    // MARK: - Product highlight (a golden duplicate outline, not a recolour)

    private func setHighlight(step: Int, on: Bool) {
        guard on, steps.indices.contains(step) else { return }
        for choice in steps[step].choices {
            guard let product = products[choice.entityName] else { continue }
            let outlineName = "ProductOutline_\(choice.entityName)"
            outlineNames.insert(outlineName)
            addOutline(to: product, name: outlineName)
        }
    }

    private func addOutline(to product: Entity, name: String) {
        removeOutline(named: name)
        let outline = product.clone(recursive:true)
        outline.name = name
        outline.scale = product.scale * 1.08
        var gold = Market.material(Market.gold, glow:0.4)
        gold.blending = .transparent(opacity:.init(floatLiteral:0.16))
        forEachModel(in: outline) { part in
            guard var model = part.components[ModelComponent.self] else { return }
            model.materials = Array(repeating: gold, count: model.materials.count)
            part.components[ModelComponent.self] = model
        }
        product.parent?.addChild(outline)
        outline.setPosition(product.position(relativeTo: product.parent), relativeTo: product.parent)
        let glow = PointLight(); glow.light.color = Market.gold; glow.light.intensity = 120; glow.light.attenuationRadius = 0.8
        glow.name = "\(name)_Light"
        outline.addChild(glow)
    }

    private func removeOutline(named name: String) {
        world.findEntity(named: name)?.removeFromParent()
    }

    private func setAllHighlightStrength(_ strength: Float) {
        for item in collectedItems {
            forEachModel(in: item) { part in
                guard var model = part.components[ModelComponent.self] else { return }
                let key = ObjectIdentifier(part)
                let original = glowMaterials[key] ?? model.materials
                glowMaterials[key] = original
                model.materials = original.map { material in
                    guard var pbr = material as? PhysicallyBasedMaterial, strength > 0 else { return material }
                    pbr.emissiveColor = .init(color:Market.gold)
                    pbr.emissiveIntensity = strength * 0.35
                    return pbr
                }
                part.components.set(model)
            }
        }
    }

    private func restoreHighlights() {
        setAllHighlightStrength(0)
        for name in outlineNames { removeOutline(named:name) }
        outlineNames.removeAll()
        for (name,entity) in products { entity.scale = collectedNames.contains(name) ? .init(repeating:0.001) : .one }
    }

    private func stop() {
        timer?.invalidate(); timer = nil
        actionTask?.cancel(); generationTask?.cancel()
        world.stopAllAnimations(recursive:true)
        tracking.stop()
        handInput.stop()
    }

    private func close(completed: Bool) {
        stop()
        if completed { appState.hasCompletedScenario = true }
        Task { @MainActor in
            await dismissImmersiveSpace()
            openWindow(id: "main")
        }
    }
}

private extension UIColor {
    func blendedWithWhite() -> UIColor { mixed(with:.white,amount:0.1) }
    func mixed(with other: UIColor, amount: CGFloat) -> UIColor {
        var r: CGFloat=0, g: CGFloat=0, b: CGFloat=0, a: CGFloat=0
        var rr: CGFloat=0, gg: CGFloat=0, bb: CGFloat=0, aa: CGFloat=0
        getRed(&r,green:&g,blue:&b,alpha:&a); other.getRed(&rr,green:&gg,blue:&bb,alpha:&aa)
        return UIColor(red:r+(rr-r)*amount,green:g+(gg-g)*amount,blue:b+(bb-b)*amount,alpha:1)
    }
}

// MARK: - On-device grocery narration

struct GroceryChoice: Hashable {
    let label: String
    let exampleBrand: String
    /// A shopper-facing trait (fair-trade, on special, new release…) that the
    /// model can match against stated shopping preferences and habits.
    let attribute: String
    let priceLevel: String
    let entityName: String

    var displayLine: String { "• \(label) — \(exampleBrand) · \(attribute) · \(priceLevel)" }
}

private struct GroceryStopTemplate {
    let title: String
    let candidates: [GroceryChoice]
    let isCheckout: Bool
}

struct ScenarioStep {
    let title: String
    let choices: [GroceryChoice]
    let reasoning: String
    /// Phrases quoted from the participant's own profile that the choice relied
    /// on, so the explanation links recorded data -> inference -> choice.
    let evidence: [String]
    let isCheckout: Bool
    let checkoutSummary: String?

    var displayEvidence: String {
        guard !evidence.isEmpty else {
            return "No specific item in your profile matched, so this is a general prediction."
        }
        return evidence.map { "• \"\($0)\"" }.joined(separator: "\n")
    }

    var displayItems: String {
        if isCheckout { return checkoutSummary ?? Self.genericBasketSummary }
        return choices.map(\.displayLine).joined(separator: "\n")
    }

    /// One line per item (or per stop at checkout), without list markers.
    var itemLines: [String] {
        displayItems.split(separator: "\n").map {
            $0.trimmingCharacters(in: CharacterSet(charactersIn: "• ").union(.whitespaces))
        }.filter { !$0.isEmpty }
    }

    // Length limits that keep every explanation readable on the panel.
    static let stopSentenceLimit = 2
    static let stopWordLimit = 40
    static let checkoutSentenceLimit = 3
    static let checkoutWordLimit = 60
    static let stopEvidenceLimit = 3
    static let checkoutEvidenceLimit = 4

    private static let templates: [GroceryStopTemplate] = [
        GroceryStopTemplate(title: "Fresh Produce", candidates: [
            GroceryChoice(label:"Apples", exampleBrand:"Fresh Market", attribute:"locally grown", priceLevel:"$ low", entityName:"HeroProduct_0_Apple"),
            GroceryChoice(label:"Oranges", exampleBrand:"Orchard Select", attribute:"organic", priceLevel:"$$ mid", entityName:"HeroProduct_0_Orange"),
            GroceryChoice(label:"Bananas", exampleBrand:"Fresh Market", attribute:"fair-trade", priceLevel:"$ low", entityName:"HeroProduct_0_Banana")
        ], isCheckout: false),
        GroceryStopTemplate(title: "Dairy & Health", candidates: [
            GroceryChoice(label:"Milk", exampleBrand:"Farmhouse", attribute:"classic full cream", priceLevel:"$ low", entityName:"HeroProduct_1_Milk"),
            GroceryChoice(label:"Yoghurt", exampleBrand:"Farmhouse", attribute:"new flavour", priceLevel:"$$ mid", entityName:"HeroProduct_1_Yoghurt"),
            GroceryChoice(label:"Cheese", exampleBrand:"Farmhouse", attribute:"on special", priceLevel:"$$ mid", entityName:"HeroProduct_1_Cheese")
        ], isCheckout: false),
        GroceryStopTemplate(title: "Pantry Snacks", candidates: [
            GroceryChoice(label:"Snack Mix", exampleBrand:"Everyday Range", attribute:"new release", priceLevel:"$$ mid", entityName:"Product_Snacks_0_0"),
            GroceryChoice(label:"Crackers", exampleBrand:"Everyday Range", attribute:"on special", priceLevel:"$ low", entityName:"Product_Snacks_0_1"),
            GroceryChoice(label:"Nuts", exampleBrand:"Everyday Range", attribute:"fair-trade", priceLevel:"$$ mid", entityName:"Product_Snacks_0_2"),
            GroceryChoice(label:"Crisps", exampleBrand:"Everyday Range", attribute:"classic", priceLevel:"$ low", entityName:"Product_Snacks_0_3")
        ], isCheckout: false),
        GroceryStopTemplate(title: "Drinks", candidates: [
            GroceryChoice(label:"Water", exampleBrand:"Spring Select", attribute:"value pack", priceLevel:"$ low", entityName:"Product_BeveragesR_0_0"),
            GroceryChoice(label:"Juice", exampleBrand:"Orchard Select", attribute:"organic", priceLevel:"$$ mid", entityName:"Product_BeveragesR_0_1"),
            GroceryChoice(label:"Cola", exampleBrand:"Classic Cola", attribute:"classic", priceLevel:"$ low", entityName:"Product_BeveragesR_0_2"),
            GroceryChoice(label:"Tea", exampleBrand:"Daily Brew", attribute:"fair-trade", priceLevel:"$$ mid", entityName:"Product_BeveragesR_0_3")
        ], isCheckout: false),
        GroceryStopTemplate(title: "At the Checkout", candidates: [], isCheckout: true)
    ]

    private static let genericBasketSummary = "Fresh Produce: apples, oranges\nDairy & Health: milk, yoghurt\nPantry Snacks: snack mix, crackers\nDrinks: water, juice"

    @MainActor
    static func generate(profile: PersonaProfile) async -> [ScenarioStep] {
        let evidenceCategories: Set<String> = ["Purchasing Behaviour", "Economic Categories"]
        let evidence = profile.categories
            .filter { evidenceCategories.contains($0.title) }
            .map { "\($0.title): \(String($0.content.prefix(1400)))" }
            .joined(separator: "\n")
        let instructions = """
        Make a simulated grocery prediction from the supplied profile evidence. For each stop, select exactly two distinct options from the supplied candidate list that best fit the participant's Purchasing Behaviour and Economic Categories, matching each option's trait and price level against stated shopping preferences, habits and economic categories. Use only that evidence, and only signals about food, groceries, shopping habits, shopping preferences or economic category; ignore unrelated items such as services, travel, postal parcels or permits. The result is a likely simulated selection, never a verified purchase or a claim of fact.
        Write simple, plain English and always speak directly to the participant as "you" and "your", never "the participant". Explain the selection briefly, naming the profile signal behind it. Quote the profile phrases you relied on exactly as written. Do not use markdown. Do not invent purchases, brands, prices, financial facts, demographics, health information, confidence scores or statistics. At checkout, summarise the selected basket and describe only an evidence-supported grocery shopping pattern; state the limitation when evidence is insufficient.
        """

        var result: [ScenarioStep] = []
        for template in templates {
            guard !Task.isCancelled else { return [] }
            if template.isCheckout {
                let summary = basketSummary(from: result)
                // The checkout recaps every profile signal the trip relied on.
                var combined: [String] = []
                for phrase in result.flatMap(\.evidence) where !combined.contains(phrase) { combined.append(phrase) }
                let tags = Array(combined.prefix(checkoutEvidenceLimit))
                var reasoning = "This basket summarises simulated selections. The algorithm can use only the available purchasing and economic profile sections, so it cannot verify purchases or infer personal finances."
                if !evidence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   case .available = SystemLanguageModel.default.availability {
                    do {
                        let session = LanguageModelSession(instructions: instructions)
                        let response = try await session.respond(
                            to: "Checkout basket: \(summary). In one paragraph of at most \(checkoutSentenceLimit) short sentences (\(checkoutWordLimit) words maximum), tell the participant what this grocery basket suggests about their shopping. Mention only these profile signals: \(quoted(tags)). Do not use any other profile label. Profile evidence:\n\(evidence)",
                            generating: ScenarioNarration.self
                        )
                        let generated = tidied(response.content.reasoning, maxSentences: checkoutSentenceLimit, maxWords: checkoutWordLimit)
                        if isAcceptable(generated, items: [], tags: tags) { reasoning = generated }
                    } catch {
                        print("[Scenario] Checkout reasoning fallback: \(error)")
                    }
                }
                result.append(ScenarioStep(title:template.title,choices:[],reasoning:reasoning,evidence:tags,isCheckout:true,checkoutSummary:summary))
                continue
            }

            let fallbackChoices = Array(template.candidates.prefix(2))
            var choices = fallbackChoices
            var reasoning = "These are generic simulated selections. There is not enough available purchasing or economic profile evidence to personalise the prediction."
            var cited: [String] = []
            let suppliedCandidates = template.candidates.enumerated().map {
                "\($0.offset): \($0.element.label) (\($0.element.exampleBrand), \($0.element.attribute), \($0.element.priceLevel))"
            }.joined(separator: "; ")

            if !evidence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               case .available = SystemLanguageModel.default.availability {
                do {
                    // 1. Choose the items and the profile phrases behind them.
                    let session = LanguageModelSession(instructions: instructions)
                    let response = try await session.respond(
                        to: "Stop: \(template.title). Candidate options: \(suppliedCandidates). Return exactly two distinct zero-based candidate indexes that best fit the profile evidence, and the profile phrases that support them. Profile evidence:\n\(evidence)",
                        generating: GroceryPrediction.self
                    )
                    if let selected = validatedChoices(response.content.selectedOptionIndexes, from: template.candidates) {
                        choices = selected
                        cited = validatedEvidence(response.content.evidencePhrases, in: evidence)
                        // 2. Explain only those items, using only those phrases.
                        let names = choices.map(\.label)
                        let details = choices.map { "\($0.label) (\($0.exampleBrand), \($0.attribute), \($0.priceLevel))" }.joined(separator: " and ")
                        let explanation = try await LanguageModelSession(instructions: instructions).respond(
                            to: "Your replica chose \(details) at the \(template.title) stop. In at most \(stopSentenceLimit) short sentences (\(stopWordLimit) words maximum), tell the participant why these two items fit their data. Name both items: \(names.joined(separator: " and ")). Mention only these profile signals: \(quoted(cited)). Do not mention any other item or profile label.",
                            generating: GroceryExplanation.self
                        )
                        let generated = tidied(explanation.content.reasoning, maxSentences: stopSentenceLimit, maxWords: stopWordLimit)
                        reasoning = isAcceptable(generated, items: names, tags: cited) ? generated : templateReason(items: names, tags: cited)
                        print("[Scenario] Prediction for \(template.title): \(choices.map(\.label).joined(separator: ", "))")
                    } else {
                        print("[Scenario] Invalid product prediction for \(template.title); using generic fallback")
                    }
                } catch {
                    print("[Scenario] Prediction fallback for \(template.title): \(error)")
                }
            }
            result.append(ScenarioStep(title:template.title,choices:choices,reasoning:reasoning,evidence:cited,isCheckout:false,checkoutSummary:nil))
        }
        return result
    }

    /// Profile labels the persona prompts can produce (shopping habits,
    /// shopping preferences and spending habits). An explanation may only use
    /// the ones shown as data tags at that stop.
    static let profileLabels = [
        "Binge Shoppers", "Compulsive Buyers", "Early Adopter", "Impulsive Buyers", "Over Spenders",
        "Research Purchasers", "Targeted Purchasers", "Trendsetter", "Window Shoppers",
        "Added Value", "Brand New & Contemporary", "Classic & Traditional", "Discounts", "Eco Friendly & Green",
        "Ethical & Fair Trade", "Luxury", "No Discounts", "Retro & Vintage", "Second Hand", "Bargains & Sales",
        "Reliability & Safety", "Thrill Seeking",
        "Living on a Budget", "High Spender", "Deal Seeker", "Discount Shopper", "Price Conscious",
    ]

    /// True when the text names every chosen item and uses no profile label
    /// that is missing from the stop's data tags.
    static func isAcceptable(_ text: String, items: [String], tags: [String]) -> Bool {
        let lowered = text.lowercased()
        guard !lowered.isEmpty else { return false }
        for item in items {
            let name = item.lowercased()
            let singular = name.hasSuffix("s") ? String(name.dropLast()) : name
            guard lowered.contains(name) || lowered.contains(singular) else { return false }
        }
        let allowed = tags.map { $0.lowercased() }
        for label in profileLabels {
            let key = label.lowercased()
            let stem = key.hasSuffix("s") ? String(key.dropLast()) : key
            guard lowered.contains(stem) else { continue }
            if !allowed.contains(where: { $0.contains(stem) || stem.contains($0) }) { return false }
        }
        return true
    }

    /// Plain explanation used when the model's text fails isAcceptable.
    static func templateReason(items: [String], tags: [String]) -> String {
        let names = items.map { $0.lowercased() }.joined(separator: " and ")
        guard !tags.isEmpty else {
            return "Your replica chose \(names) as everyday staples. Your data had no specific grocery signal for this stop."
        }
        return "Your replica chose \(names) because your data mentions \(quoted(tags))."
    }

    private static func quoted(_ tags: [String]) -> String {
        tags.isEmpty ? "none" : tags.map { "\"\($0)\"" }.joined(separator: ", ")
    }

    private static func validatedChoices(_ indexes: [Int], from candidates: [GroceryChoice]) -> [GroceryChoice]? {
        var uniqueIndexes: [Int] = []
        for index in indexes where candidates.indices.contains(index) && !uniqueIndexes.contains(index) {
            uniqueIndexes.append(index)
        }
        guard uniqueIndexes.count >= 2 else { return nil }
        return uniqueIndexes.prefix(2).map { candidates[$0] }
    }

    /// Keeps only quotes that really occur in the supplied evidence, so the
    /// panel never attributes an invented signal to the participant.
    static func validatedEvidence(_ phrases: [String], in evidence: String, limit: Int = stopEvidenceLimit) -> [String] {
        let haystack = evidence.lowercased()
        var kept: [String] = []
        for phrase in phrases {
            let trimmed = phrase.trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”‘’•-*. ").union(.whitespacesAndNewlines))
            guard trimmed.count >= 3, trimmed.count <= 80,
                  haystack.contains(trimmed.lowercased()),
                  !kept.contains(where: { $0.lowercased() == trimmed.lowercased() }) else { continue }
            kept.append(trimmed)
        }
        return Array(kept.prefix(limit))
    }

    /// Strips markdown and list markers, then keeps whole sentences up to the
    /// sentence and word limits. Never cuts inside a sentence; a single
    /// over-long first sentence is kept whole rather than broken mid-thought.
    static func tidied(_ text: String, maxSentences: Int, maxWords: Int) -> String {
        var cleaned = text
        for token in ["**", "__", "`", "#"] { cleaned = cleaned.replacingOccurrences(of: token, with: "") }
        cleaned = cleaned.split(whereSeparator: \.isNewline).map { line -> String in
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            while let first = trimmed.first, "-*•".contains(first) {
                trimmed = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            return trimmed
        }.filter { !$0.isEmpty }.joined(separator: " ")
        cleaned = cleaned.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        var sentences: [String] = []
        cleaned.enumerateSubstrings(in: cleaned.startIndex..<cleaned.endIndex, options: .bySentences) { sentence, _, _, _ in
            if let sentence = sentence?.trimmingCharacters(in: .whitespaces), !sentence.isEmpty { sentences.append(sentence) }
        }
        var kept: [String] = []
        var words = 0
        for sentence in sentences.prefix(maxSentences) {
            let count = sentence.split(whereSeparator: \.isWhitespace).count
            if !kept.isEmpty && words + count > maxWords { break }
            kept.append(sentence)
            words += count
        }
        let joined = kept.joined(separator: " ")
        return joined.prefix(1).uppercased() + joined.dropFirst()
    }

    private static func basketSummary(from steps: [ScenarioStep]) -> String {
        steps.filter { !$0.isCheckout }.map { step in
            "\(step.title): \(step.choices.map { $0.label.lowercased() }.joined(separator: ", "))"
        }.joined(separator: "\n")
    }
}

/// The explanation for one stop, written after the items are chosen.
@Generable
struct GroceryExplanation {
    @Guide(description: "At most two short, plain-English sentences (40 words maximum), addressed to the participant as 'you', naming both chosen items and explaining why they fit the listed profile signals.")
    var reasoning: String
}

@Generable
struct ScenarioNarration {
    @Guide(description: "One paragraph of at most three short, plain-English sentences (60 words maximum), addressed to the participant as 'you', about what the grocery basket suggests.")
    var reasoning: String
}

/// Structured output keeps the model's choices tied to visible shelf entities.
@Generable
struct GroceryPrediction {
    @Guide(description: "Exactly two distinct zero-based indexes from the candidate options.", .count(2), .element(.range(0...3)))
    var selectedOptionIndexes: [Int]

    @Guide(description: "One to three short phrases copied word-for-word from the profile evidence about food, groceries, shopping habits, shopping preferences or economic category that the selection relies on.", .maximumCount(3))
    var evidencePhrases: [String]
}
