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

    /// Distance from the eyes to the panel, normally and with "Move closer"
    /// (closer text is easier to read without glasses).
    static let overlayDistance: Float = 1.35
    static let closerOverlayDistance: Float = 0.9
    /// The panel's centre sits this far below the straight-ahead line…
    static let panelCentreDropDegrees: Float = 4
    /// …but its top never goes higher than this as text grows…
    static let panelTopMaxDegrees: Float = 12
    /// …and the reading controls under the buttons never go lower than this,
    /// so the cart's front edge (~25° down) never hides them. A panel too tall
    /// for that space (about 38° of view) splits into two pages.
    static let overlayLowestDegrees: Float = 26
    /// visionOS renders attachments at roughly this many points per metre.
    static let pointsPerMetre: Float = 1360

    /// Panel width at Standard text; it grows with the text size up to the maximum.
    static let panelWidth: CGFloat = 940
    static let panelMaxWidth: CGFloat = 1240
    static let panelToButtonsGap: CGFloat = 70        // ≈ 0.05 m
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
    /// A−, A+, Move closer and the page buttons (at least 60 points tall).
    static let smallButtonHeight: CGFloat = 64
    static let smallButtonLabelSize: CGFloat = 24

    // Moving between stops (the route itself is in StorePath).
    /// Automatic walking pace (metres per second); pushing goes up to maxPushSpeed.
    static let viewerWalkSpeed: Float = 0.9
    /// Time to speed up from standing to walking pace (and to slow down again).
    static let walkRampSeconds: Float = 0.5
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

    /// Height of END/NEXT plus the reading controls under the panel (points).
    static var controlsStackHeight: CGFloat { buttonHeight + controlsPadding * 2 + 18 + smallButtonHeight + 20 + 18 + smallButtonHeight + 20 }
}

// MARK: - Scenario menu (2D window)

struct ScenariosMenuView: View {

    @EnvironmentObject var appState: AppState
    @Environment(\.openImmersiveSpace) var openImmersiveSpace
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var isPreparing = false
    @State private var showReadingComfort = false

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
                } else if !appState.hasCompletedScenario && showReadingComfort {
                    // "Reading comfort" comes just before the supermarket opens.
                    ReadingComfortView {
                        showReadingComfort = false
                        Task { await launchGroceryShopping() }
                    }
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
                                showReadingComfort = true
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
            #if DEBUG
            .onAppear {
                // `--preview-reading-comfort` opens the screen directly (the simulator can't tap).
                if ProcessInfo.processInfo.arguments.contains("--preview-reading-comfort") { showReadingComfort = true }
            }
            #endif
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
    struct EvidenceLine: Equatable, Hashable {
        let symbol: String
        let source: String
        let text: String
    }

    let title: String
    let stepNumber: Int
    let stepCount: Int
    let isCheckout: Bool
    let items: [String]
    let reasoning: String
    let note: String?
    let evidence: [EvidenceLine]
    let chip: String?

    init(step: ScenarioStep, stepIndex: Int, stepCount: Int) {
        title = step.title
        stepNumber = stepIndex + 1
        self.stepCount = stepCount
        isCheckout = step.isCheckout
        items = step.itemLines
        reasoning = step.reasoning
        note = step.littleData ? ScenarioStep.littleDataNote : nil
        // The participant's exact data, never the model's rewording.
        evidence = step.evidence.map {
            EvidenceLine(symbol: $0.source.symbol, source: $0.source.label,
                         text: $0.source == .googleMaps ? $0.text : "\u{201C}\($0.text)\u{201D}")
        }
        chip = step.profileChip
    }

    // First person: the participant is the replica.
    var itemsHeading: String { isCheckout ? "YOUR BASKET" : "YOU PICKED" }
    var reasonHeading: String { isCheckout ? "WHAT YOUR BASKET SHOWS" : "WHY YOU PICKED THESE" }
}

private enum PanelStyle {
    static let green = Color(red: 0.0, green: 0.510, blue: 0.282)
    static let red = Color(red: 0.75, green: 0.15, blue: 0.15)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.09)
    static let paper = Color(red: 0.992, green: 0.992, blue: 0.985)
    static let footer = "Simulated prediction from your uploaded data — not a record of real purchases."
    static let noEvidence = "No food or shopping data matched, so this choice comes from your general shopping profile."
    static let intro = "In this supermarket, you are your digital replica. Everything you pick is predicted from your own data."
}

/// Panel width for a text size: a little wider as text grows, up to a maximum.
func panelWidth(for scale: CGFloat) -> CGFloat {
    min(SeatedLayout.panelWidth * (1 + (scale - 1) * 0.6), SeatedLayout.panelMaxWidth)
}

/// The white-and-green panel frame shared by every panel.
private struct PanelFrame<Content: View>: View {
    let scale: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(SeatedLayout.panelPadding)
            .frame(width: panelWidth(for: scale), alignment: .leading)
            .background(PanelStyle.paper, in: RoundedRectangle(cornerRadius: SeatedLayout.panelCornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: SeatedLayout.panelCornerRadius)
                    .strokeBorder(PanelStyle.green, lineWidth: SeatedLayout.panelBorderWidth)
            }
    }
}

/// Title and "STEP X OF 5", scaled.
private struct PanelHeader: View {
    let title: String
    let step: String?
    let scale: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: SeatedLayout.titleSize * scale, weight: .bold))
                .foregroundStyle(PanelStyle.green)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 24)
            if let step {
                Text(step)
                    .font(.system(size: SeatedLayout.stepLabelSize * scale, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(PanelStyle.green)
                    .fixedSize()
            }
        }
    }
}

private struct GroceryPredictionPanel: View {
    let content: GroceryPanelContent
    let scale: CGFloat
    /// Tallest the panel may be (points) before it splits into pages.
    let maxHeight: CGFloat
    @State private var heights: [String: CGFloat] = [:]
    @State private var page = 0

    /// One line of the panel. Pages break between blocks, never inside one.
    private enum Block: Hashable {
        case item(Int), sentence(Int), note, evidence(Int), noEvidence, chip, footer

        /// 0 what you picked, 1 why, 2 your data, 3 footer (no heading).
        var section: Int {
            switch self {
            case .item: 0
            case .sentence, .note: 1
            case .evidence, .noEvidence, .chip: 2
            case .footer: 3
            }
        }
        var key: String { "\(self)" }
    }

    /// The explanation split into sentences, so a long one can continue on the next page.
    private var sentences: [String] {
        var result: [String] = []
        var current = ""
        let characters = Array(content.reasoning)
        for (index, character) in characters.enumerated() {
            current.append(character)
            let next = index + 1 < characters.count ? characters[index + 1] : " "
            if ".!?".contains(character), next == " " {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { result.append(rest) }
        return result.isEmpty ? [content.reasoning] : result
    }

    private var blocks: [Block] {
        var list = content.items.indices.map(Block.item) + sentences.indices.map(Block.sentence)
        if content.note != nil { list.append(.note) }
        list += content.evidence.isEmpty ? [Block.noEvidence] : content.evidence.indices.map(Block.evidence)
        if content.chip != nil { list.append(.chip) }
        return list + [Block.footer]
    }

    /// One page if everything fits. Otherwise whole sections per page if they
    /// fit (what you picked and why / your data, then one section per page),
    /// and only if a section is still too tall, pages filled line by line.
    private var pages: [[Block]] {
        let all = blocks
        if let whole = heights["whole"], whole <= maxHeight { return [all] }
        let available = maxHeight - pagerHeight - 4
        let bySection = Dictionary(grouping: all, by: \.section)
        let s = (0...3).map { bySection[$0] ?? [] }
        for layout in [[s[0] + s[1], s[2] + s[3]], [s[0], s[1], s[2] + s[3]]] {
            if layout.allSatisfy({ (height(of: $0) ?? .infinity) <= available }) { return layout }
        }
        guard height(of: all) != nil else { return [s[0] + s[1], s[2] + s[3]] }   // not measured yet
        var result: [[Block]] = []
        var current: [Block] = []
        for block in all {
            if !current.isEmpty, (height(of: current + [block]) ?? .infinity) > available {
                result.append(current)
                current = []
            }
            current.append(block)
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    /// Height of a page's content (without the pager), from the measured parts.
    private func height(of page: [Block]) -> CGFloat? {
        guard let header = heights["header"], let heading = heights["heading"] else { return nil }
        var total = header + SeatedLayout.panelPadding * 2
        var lastSection = -1
        for block in page {
            guard let h = heights[block.key] else { return nil }
            if block.section != lastSection {
                total += SeatedLayout.sectionSpacing * scale
                if block.section < 3 { total += heading + 10 * scale }
                lastSection = block.section
            } else {
                total += innerSpacing(block.section)
            }
            total += h
        }
        return total
    }

    private func innerSpacing(_ section: Int) -> CGFloat { (section == 2 ? 12 : 10) * scale }

    private var contentWidth: CGFloat { panelWidth(for: scale) - SeatedLayout.panelPadding * 2 }

    var body: some View {
        let layout = pages
        let current = min(page, layout.count - 1)
        PanelFrame(scale: scale) {
            if layout.count == 1 {
                pageView(layout[0])
            } else {
                VStack(alignment: .leading, spacing: SeatedLayout.sectionSpacing * scale) {
                    // Last resort only: a page that still doesn't fit scrolls, with a visible indicator.
                    ViewThatFits(in: .vertical) {
                        pageView(layout[current])
                        ScrollView { pageView(layout[current]) }.scrollIndicators(.visible)
                    }
                    .frame(maxHeight: maxHeight - pagerHeight - SeatedLayout.panelPadding * 2)
                    HStack {
                        if current > 0 { pagerButton("\u{2039} Back") { page = current - 1 } }
                        Spacer()
                        Text("Page \(current + 1) of \(layout.count)")
                            .font(.system(size: SeatedLayout.footerSize * scale))
                            .foregroundStyle(PanelStyle.ink.opacity(0.8))
                        Spacer()
                        if current < layout.count - 1 { pagerButton("More \u{203A}") { page = current + 1 } }
                    }
                }
            }
        }
        // Measures the whole panel and each part without affecting layout.
        .background { measurements.hidden() }
        .onChange(of: content) { page = 0 }
        .onChange(of: scale) { page = 0 }
        #if DEBUG
        // `--preview-page N` opens on page N (1-based) for screenshots.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "--preview-page"), index + 1 < arguments.count,
               let number = Int(arguments[index + 1]) { page = max(number - 1, 0) }
        }
        #endif
    }

    private var measurements: some View {
        ZStack {
            PanelFrame(scale: scale) { pageView(blocks) }
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights["whole"] = $0 }
            measured("header") { PanelHeader(title: content.title, step: stepLabel, scale: scale) }
            measured("heading") { headingText(content.itemsHeading) }
            ForEach(blocks, id: \.self) { block in
                measured(block.key) { blockView(block) }
            }
        }
    }

    private func measured<V: View>(_ key: String, @ViewBuilder _ view: () -> V) -> some View {
        view()
            .frame(width: contentWidth, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[key] = $0 }
    }

    private var stepLabel: String { "STEP \(content.stepNumber) OF \(content.stepCount)" }

    private var pagerHeight: CGFloat { SeatedLayout.smallButtonHeight + SeatedLayout.sectionSpacing * scale }

    private func pagerButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: SeatedLayout.smallButtonLabelSize, weight: .bold))
                .foregroundStyle(.white)
                .frame(minWidth: 150, minHeight: SeatedLayout.smallButtonHeight)
                .padding(.horizontal, 12)
                .background(PanelStyle.green, in: RoundedRectangle(cornerRadius: 16))
                .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
    }

    private func heading(for section: Int) -> String {
        switch section {
        case 0: content.itemsHeading
        case 1: content.reasonHeading
        default: "BASED ON YOUR DATA"
        }
    }

    private func pageView(_ page: [Block]) -> some View {
        let sections = Array(Set(page.map(\.section))).sorted()
        return VStack(alignment: .leading, spacing: SeatedLayout.sectionSpacing * scale) {
            PanelHeader(title: content.title, step: stepLabel, scale: scale)
            ForEach(sections, id: \.self) { section in
                let lines = page.filter { $0.section == section }
                if section == 3 {
                    ForEach(lines, id: \.self) { blockView($0) }
                } else {
                    VStack(alignment: .leading, spacing: 10 * scale) {
                        headingText(heading(for: section))
                        VStack(alignment: .leading, spacing: innerSpacing(section)) {
                            // Sentences on the same page read as one paragraph.
                            let said = lines.compactMap { line -> String? in
                                if case .sentence(let index) = line { return sentences[index] } else { return nil }
                            }
                            if !said.isEmpty { bodyText(said.joined(separator: " ")) }
                            ForEach(lines.filter { if case .sentence = $0 { false } else { true } }, id: \.self) { blockView($0) }
                        }
                    }
                }
            }
        }
    }

    private func headingText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: SeatedLayout.headingSize * scale, weight: .semibold))
            .tracking(1)
            .foregroundStyle(PanelStyle.ink)
    }

    @ViewBuilder
    private func blockView(_ block: Block) -> some View {
        switch block {
        case .item(let index):
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Circle().fill(PanelStyle.green).frame(width: 10 * scale, height: 10 * scale)
                bodyText(content.items[index])
            }
        case .sentence(let index):
            bodyText(sentences[index])
        case .note:
            bodyText(content.note ?? "", italic: true)
        case .noEvidence:
            bodyText(PanelStyle.noEvidence)
        case .evidence(let index):
            let line = content.evidence[index]
            HStack(alignment: .firstTextBaseline, spacing: 12 * scale) {
                Image(systemName: line.symbol)
                    .font(.system(size: SeatedLayout.bodySize * scale * 0.85, weight: .semibold))
                    .foregroundStyle(PanelStyle.green)
                    .frame(width: 30 * scale)
                Text("\(Text(line.source + ": ").bold())\(line.text)")
                    .font(.system(size: SeatedLayout.bodySize * scale))
                    .foregroundStyle(PanelStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .chip:
            Text(content.chip ?? "")
                .font(.system(size: SeatedLayout.tagSize * scale, weight: .semibold))
                .foregroundStyle(PanelStyle.green)
                .padding(.horizontal, 18).padding(.vertical, 8)
                .background(PanelStyle.green.opacity(0.12), in: Capsule())
                .overlay { Capsule().strokeBorder(PanelStyle.green.opacity(0.5), lineWidth: 1.5) }
        case .footer:
            Text(PanelStyle.footer)
                .font(.system(size: max(SeatedLayout.footerSize * scale, 18)))
                .foregroundStyle(PanelStyle.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Body text always wraps in full (never truncated to one line).
    private func bodyText(_ text: String, italic: Bool = false) -> some View {
        Text(text)
            .font(.system(size: SeatedLayout.bodySize * scale))
            .italic(italic)
            .lineSpacing(SeatedLayout.bodyLineSpacing * scale)
            .foregroundStyle(PanelStyle.ink)
            .fixedSize(horizontal: false, vertical: true)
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

/// Text size (A− / A+) and panel distance, always available under the buttons.
private struct ReadingControls: View {
    let size: ReadingTextSize
    let isCloser: Bool
    let onSmaller: () -> Void
    let onLarger: () -> Void
    let onDistance: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text("Text size")
                .font(.system(size: SeatedLayout.smallButtonLabelSize, weight: .semibold))
                .foregroundStyle(PanelStyle.ink)
            button("A\u{2212}", enabled: size.smaller != nil, action: onSmaller)
            button("A+", enabled: size.larger != nil, action: onLarger)
            Spacer(minLength: 12)
            button(isCloser ? "Move back" : "Move closer", enabled: true, action: onDistance)
        }
        .padding(.horizontal, SeatedLayout.controlsPadding + 4)
        .padding(.vertical, 10)
        .frame(width: SeatedLayout.buttonWidth * 2 + SeatedLayout.buttonSpacing + SeatedLayout.controlsPadding * 2)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
    }

    private func button(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        return Button(action: action) {
            Text(title)
                .font(.system(size: SeatedLayout.smallButtonLabelSize, weight: .bold))
                .foregroundStyle(PanelStyle.green)
                .frame(minWidth: SeatedLayout.smallButtonHeight + 26, minHeight: SeatedLayout.smallButtonHeight)
                .padding(.horizontal, 10)
                .background(PanelStyle.paper, in: shape)
                .overlay { shape.strokeBorder(PanelStyle.green, lineWidth: 3) }
                .contentShape(.hoverEffect, shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

/// Always shown under the reading controls: lets the participant have the replica
/// move by itself instead of pushing the cart. Shows the current choice once automatic.
private struct MoveModeControl: View {
    let isAutomatic: Bool
    let onAutoMove: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        Button(action: onAutoMove) {
            Text(isAutomatic ? "Moving automatically \u{2713}" : "Move automatically")
                .font(.system(size: SeatedLayout.smallButtonLabelSize, weight: .bold))
                .foregroundStyle(isAutomatic ? .white : PanelStyle.green)
                .frame(minHeight: SeatedLayout.smallButtonHeight)
                .padding(.horizontal, 28)
                .background(isAutomatic ? PanelStyle.green : PanelStyle.paper, in: shape)
                .overlay { shape.strokeBorder(PanelStyle.green, lineWidth: 3) }
                .contentShape(.hoverEffect, shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .disabled(isAutomatic)
        .padding(.horizontal, SeatedLayout.controlsPadding + 4)
        .padding(.vertical, 10)
        .frame(width: SeatedLayout.buttonWidth * 2 + SeatedLayout.buttonSpacing + SeatedLayout.controlsPadding * 2)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
    }
}

/// What sits above the buttons.
enum GroceryOverlayMode: Equatable {
    /// Before the first stop: "you are your digital replica", with a progress line.
    case intro(progress: String)
    /// A status line while moving; `offerAutoMove` adds "Move automatically" (hands mode only).
    case status(String, offerAutoMove: Bool)
    case loading(title: String, stepNumber: Int, stepCount: Int)
    case panel(GroceryPanelContent)
}

/// Same frame and header as the explanation panel, so nothing jumps when it fills in.
private struct GroceryLoadingPanel: View {
    let title: String
    let stepNumber: Int
    let stepCount: Int
    let scale: CGFloat

    var body: some View {
        PanelFrame(scale: scale) {
            VStack(alignment: .leading, spacing: SeatedLayout.sectionSpacing * scale) {
                PanelHeader(title: title, step: "STEP \(stepNumber) OF \(stepCount)", scale: scale)
                HStack(spacing: 16) {
                    ProgressView().tint(PanelStyle.green)
                    Text("Working out your choices…")
                        .font(.system(size: SeatedLayout.bodySize * scale))
                        .foregroundStyle(PanelStyle.ink)
                }
            }
        }
    }
}

/// The short panel before the first stop.
private struct GroceryIntroPanel: View {
    let progress: String
    let scale: CGFloat

    var body: some View {
        PanelFrame(scale: scale) {
            VStack(alignment: .leading, spacing: SeatedLayout.sectionSpacing * scale) {
                PanelHeader(title: "Your supermarket", step: nil, scale: scale)
                Text(PanelStyle.intro)
                    .font(.system(size: SeatedLayout.bodySize * scale))
                    .foregroundStyle(PanelStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    if progress.hasPrefix("Preparing") { ProgressView().tint(PanelStyle.green) }
                    Text(progress)
                        .font(.system(size: SeatedLayout.footerSize * scale))
                        .foregroundStyle(PanelStyle.ink.opacity(0.8))
                }
            }
        }
    }
}

/// Panel, then END/NEXT, then the reading controls. The overlay reports its
/// size so the seated placement keeps the buttons directly under the panel
/// however tall the panel grows.
private struct GroceryScenarioOverlay: View {
    let mode: GroceryOverlayMode
    let textSize: ReadingTextSize
    let isCloser: Bool
    let maxPanelHeight: CGFloat
    let nextTitle: String
    let nextEnabled: Bool
    let onEnd: () -> Void
    let onNext: () -> Void
    /// True once the replica moves by itself (chosen, or hands unavailable).
    let isAutoMove: Bool
    let onAutoMove: () -> Void
    let onSmaller: () -> Void
    let onLarger: () -> Void
    let onDistance: () -> Void
    /// (whole overlay height, panel height), in points.
    let onSizeChange: (CGFloat, CGFloat) -> Void
    @State private var panelHeight: CGFloat = 0
    @State private var totalHeight: CGFloat = 0

    var body: some View {
        let scale = textSize.scale
        VStack(spacing: SeatedLayout.panelToButtonsGap) {
            Group {
                switch mode {
                case .intro(let progress):
                    GroceryIntroPanel(progress: progress, scale: scale)
                case .status(let text, _):
                    VStack(spacing: 18) {
                        Text(text)
                            .font(.system(size: SeatedLayout.statusLabelSize * scale, weight: .semibold))
                            .foregroundStyle(PanelStyle.ink)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(PanelStyle.paper, in: Capsule())
                            .overlay { Capsule().strokeBorder(PanelStyle.green, lineWidth: 3) }
                    }
                case .loading(let title, let stepNumber, let stepCount):
                    GroceryLoadingPanel(title: title, stepNumber: stepNumber, stepCount: stepCount, scale: scale)
                case .panel(let content):
                    GroceryPredictionPanel(content: content, scale: scale, maxHeight: maxPanelHeight)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0; onSizeChange(totalHeight, panelHeight) }
            VStack(spacing: 18) {
                GroceryScenarioControls(nextTitle: nextTitle, nextEnabled: nextEnabled, onEnd: onEnd, onNext: onNext)
                ReadingControls(size: textSize, isCloser: isCloser, onSmaller: onSmaller, onLarger: onLarger, onDistance: onDistance)
                MoveModeControl(isAutomatic: isAutoMove, onAutoMove: onAutoMove)
            }
        }
        .frame(width: SeatedLayout.panelMaxWidth)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { totalHeight = $0; onSizeChange(totalHeight, panelHeight) }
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
    /// The hanging aisle sign that marks this stop (it glows while heading there).
    let sign: String
    /// Waypoints the participant moves through from their previous stop; the
    /// last one is where they stand to shop.
    let viewerPath: [FloorPoint]
    /// The way they face once there (towards the shelf or counter).
    let viewerFacing: Float
    /// Farthest the panel may be at this stop, so the shelf in front never covers it.
    let panelDistance: Float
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
    /// The participant starts just outside the entrance gate, facing into the store.
    static let viewerStart = MixWallLayout.viewerStart
    static let viewerStartFacing = MixWallLayout.viewerStartFacing
    /// Minimum clearance between the participant (and their cart) and shelves,
    /// tables, walls or shoppers.
    static let clearance: Float = 0.5

    /// First person: each stop's last waypoint is where the participant stands
    /// and `viewerFacing` turns them to face the shelf (their cart stays parked
    /// beside them while they do). Generated from the MixWall scene.
    static let stops: [StoreStop] = MixWallLayout.stops

    /// Footprints of everything a path must keep clear of (MixWall fixtures and
    /// walls), plus the shoppers' walking boxes.
    static let obstacles: [FloorObstacle] = MixWallLayout.obstacles + shoppers.map {
        FloorObstacle(name: $0.name, minX: $0.minX, maxX: $0.maxX, minZ: $0.minZ, maxZ: $0.maxZ)
    }

    /// Background shoppers: spawn spot plus the box their animation stays inside.
    /// buildNPCs() and tick() read their spots from here.
    struct Shopper { let name: String; let spot: FloorPoint; let minX: Float, maxX: Float, minZ: Float, maxZ: Float }
    static let shoppers: [Shopper] = MixWallLayout.shoppers
}

/// Moves the participant's viewpoint (and the cart in front of them) along
/// one leg of StorePath. A plain value type: the immersive view steps it every
/// frame and the clearance check steps exactly the same code offline.
struct GroceryTripMotion {
    struct Pose: Equatable {
        var position: FloorPoint
        var yaw: Float
        var forward: FloorPoint { FloorPoint(-sin(yaw), -cos(yaw)) }
        var right: FloorPoint { FloorPoint(cos(yaw), -sin(yaw)) }
    }
    /// `face` is the last turn of a leg, towards the shelf: the cart stays parked meanwhile.
    enum Action: Equatable { case turn(Float), face(Float), walk(FloorPoint) }

    /// The participant's cart footprint in front of the viewer (largest seated
    /// size), used by the clearance check.
    static let cartNear: Float = 0.30, cartFar: Float = 1.35, cartHalfWidth: Float = 0.30

    private(set) var viewer: Pose
    /// Where the participant left the cart on arriving at a stop, until they walk on.
    private(set) var parkedAt: Pose?
    var cartIsParked: Bool { parkedAt != nil }
    private(set) var viewerIsMoving = false
    /// Walking speed this step (m/s); drives the wheels.
    private(set) var viewerSpeed: Float = 0
    /// 0…1 black-out used by the `.fade` turn style.
    private(set) var fadeOpacity: Float = 0
    var turnStyle: TurnStyle

    private var actions: [Action] = []
    private var from: Pose
    private var elapsed: Float = 0

    init(turnStyle: TurnStyle = SeatedLayout.turnStyle) {
        viewer = Pose(position: StorePath.viewerStart, yaw: StorePath.viewerStartFacing)
        from = viewer
        self.turnStyle = turnStyle
    }

    var isFinished: Bool { actions.isEmpty }
    /// True while walking (not turning); pushing only matters then.
    var isWalkingLeg: Bool { if case .walk = actions.first { return true }; return false }

    /// The participant's cart outline in store coordinates, for clearance checks.
    var cartOutline: [FloorPoint] {
        let pose = parkedAt ?? viewer
        return stride(from: Self.cartNear, through: Self.cartFar, by: 0.15).flatMap { distance in
            [Float(-1), 0, 1].map { side in
                pose.position + pose.forward * distance + pose.right * (side * Self.cartHalfWidth)
            }
        }
    }

    mutating func begin(_ stop: StoreStop) {
        actions = Self.actions(from: viewer, through: stop.viewerPath, facing: stop.viewerFacing)
        from = viewer
        elapsed = 0
        viewerSpeed = 0
        fadeOpacity = 0
    }

    /// Jumps straight to a stop (debug previews), with the cart parked as on arrival.
    mutating func place(at stop: StoreStop, from previous: FloorPoint) {
        let end = stop.viewerPath.last ?? viewer.position
        let before = stop.viewerPath.count > 1 ? stop.viewerPath[stop.viewerPath.count - 2] : previous
        let heading = atan2(-(end - before).x, -(end - before).y)
        viewer = Pose(position: end, yaw: stop.viewerFacing)
        parkedAt = abs(Self.angleDifference(stop.viewerFacing, heading)) > degrees(1) ? Pose(position: end, yaw: heading) : nil
        actions = []
        from = viewer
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
        if abs(angleDifference(facing, yaw)) > degrees(1) { actions.append(.face(facing)) }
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
    ///   the automatic pace. Turns at corners always happen by themselves.
    mutating func step(_ dt: Float, viewerSpeedCommand: Float? = nil) {
        viewerIsMoving = false
        guard let action = actions.first else { viewerSpeed = 0; return }
        viewerIsMoving = true
        elapsed += dt
        switch action {
        case .turn(let target), .face(let target):
            if case .face = action, parkedAt == nil { parkedAt = from }
            viewerSpeed = 0
            let delta = Self.angleDifference(target, from.yaw)
            switch turnStyle {
            case .smooth:
                let ramp = SeatedLayout.viewerTurnRampSeconds
                let duration = abs(delta) / degrees(SeatedLayout.viewerMaxTurnDegreesPerSecond) + ramp
                viewer.yaw = from.yaw + delta * Self.trapezoid(elapsed, duration: duration, ramp: ramp)
                if elapsed >= duration { viewer.yaw = target; advance() }
            case .fade:
                let half = SeatedLayout.fadeSeconds
                if elapsed < half {
                    fadeOpacity = elapsed / half
                } else {
                    viewer.yaw = target
                    fadeOpacity = max(0, 1 - (elapsed - half) / half)
                }
                if elapsed >= 2 * half { fadeOpacity = 0; advance() }
            }
        case .walk(let target):
            parkedAt = nil
            let remaining = simd_distance(viewer.position, target)
            let acceleration = SeatedLayout.viewerWalkSpeed / SeatedLayout.walkRampSeconds
            var desired: Float = viewerSpeedCommand ?? SeatedLayout.viewerWalkSpeed
            desired = min(desired, (2 * acceleration * remaining).squareRoot())
            viewerSpeed = desired > viewerSpeed ? min(desired, viewerSpeed + acceleration * dt)
                                                : max(desired, viewerSpeed - acceleration * dt)
            let stepLength = min(remaining, viewerSpeed * dt)
            if remaining > 0.0001 { viewer.position += (target - viewer.position) / remaining * stepLength }
            viewerIsMoving = stepLength > 0.0001
            if remaining - stepLength < 0.003 { viewer.position = target; viewerSpeed = 0; advance() }
        }
    }

    private mutating func advance() {
        actions.removeFirst()
        elapsed = 0
        from = viewer
    }
}

/// Debug check that the route keeps clear of the store. It samples the
/// waypoint lines themselves, then replays the real motion for every leg,
/// at the automatic pace and with stop-and-go pushing.
enum StorePathCheck {
    static func warnings(turnStyle: TurnStyle = .smooth) -> [String] {
        var found: [String] = []
        func note(_ message: String) { if !found.contains(message) { found.append(message) } }
        func check(_ point: FloorPoint, margin: Float, _ what: String, leg: String) {
            for obstacle in StorePath.obstacles where obstacle.distance(to: point) < margin {
                note("\(leg): \(what) within \(margin) m of \(obstacle.name)")
            }
        }
        var stand = StorePath.viewerStart
        for stop in StorePath.stops {
            for point in stop.viewerPath {
                let samples = max(1, Int(simd_distance(stand, point) / 0.05))
                for index in 0...samples {
                    check(stand + (point - stand) * Float(index) / Float(samples), margin: StorePath.clearance, "route", leg: stop.name)
                }
                stand = point
            }
        }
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
                    check(motion.viewer.position, margin: StorePath.clearance, "participant", leg: leg)
                    for point in motion.cartOutline { check(point, margin: 0.02, "participant's cart", leg: leg) }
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

    // First person: the participant IS the replica. The world is moved under
    // the seated participant so they travel the store along StorePath,
    // pushing their own cart.
    @State private var world = Entity()
    @State private var environmentLight = Entity()
    @State private var pickupInProgress = false
    @State private var lastTick: TimeInterval = 0
    @State private var collectedNames = Set<String>()
    /// Items picked into the participant's cart (later on the belt).
    @State private var collectedItems: [Entity] = []
    @State private var glowMaterials: [ObjectIdentifier: [any RealityKit.Material]] = [:]
    // The participant's cart: fixed in front of them in the seated rig.
    @State private var cart = Entity()
    @State private var cartBasket = Entity()
    @State private var cartHandleLocal = SIMD3<Float>(0, 1.05, 0.21)
    @State private var cartHandleHalfWidth: Float = 0.27
    @State private var cartHighlight = ModelEntity()
    @State private var cartWheels: [(entity: Entity, rest: simd_quatf)] = []
    @State private var wheelAngle: Float = 0
    @State private var cartHint: Entity?
    /// The cart swinging back in front of the participant after a stop.
    @State private var cartReturn: (angle: Float, progress: Float)?
    // Hands: who moves the cart, and the participant's grip and push.
    @State private var handInput = HandTrackingInput()
    @State private var pushController = CartPushController()
    @State private var controlMode = CartControlMode.auto
    @State private var hasPushedOnce = false
    @State private var lastMovementTime: TimeInterval = 0
    @State private var offerAutoMove = false
    @State private var motion = GroceryTripMotion()
    // The way to the next stop: chevrons on the floor and a halo on its sign.
    @State private var routeGuide = Entity()
    @State private var routeGuideOpacity: Float = 0
    @State private var routeGuideTarget: Float = 0
    @State private var signHalos: [String: Entity] = [:]
    @State private var shoppers: [Entity] = []
    @State private var doors: [Entity] = []
    // Seated placement: `rig` turns the whole scene to the participant's facing
    // direction; `bodyRig` holds props modelled for a standing eye height.
    @State private var rig = Entity()
    @State private var bodyRig = Entity()
    @State private var overlay: Entity?
    @State private var tracking = SeatedViewerTracking()
    @State private var viewerEye = SIMD3<Float>(0, SeatedLayout.fallbackEyeHeight, 0)
    @State private var panelContent: GroceryPanelContent?
    // Reading comfort: "Move closer" and the overlay's measured size (points).
    @State private var isCloser = false
    @State private var overlayHeight: CGFloat = 600
    @State private var overlayPanelHeight: CGFloat = 400
    // Head-anchored so they stay centred in the participant's vision: the
    // comfort vignette while moving, and the black-out for `.fade` turns.
    @State private var vignette = Entity()
    @State private var vignetteOpacity: Float = 0
    @State private var fadeCover = Entity()
    /// Shelf products by name (placeholder shapes or loaded models).
    @State private var products: [String: Entity] = [:]
    @State private var originalColors: [String: UIColor] = [:]
    @State private var outlineNames = Set<String>()

    @State private var timer: Timer?
    @State private var actionTask: Task<Void, Never>?
    @State private var generationTask: Task<Void, Never>?
    @State private var clockTime: Float = 0

    @State private var state = ExperienceState.intro
    /// Each stop's prediction, filled in as soon as it is ready (index 4 = checkout).
    @State private var steps: [ScenarioStep?] = Array(repeating: nil, count: StorePath.stops.count)
    @State private var step = 0
    @State private var sceneReady = false
    @State private var setupError: String?
    @State private var revision: UUID?

    private enum ExperienceState: Equatable { case intro, walking(Int), atStop(Int) }

    // bodyRig coordinates: Y=0 at the floor and an authored eye height of
    // SeatedLayout.authoredEyeHeight (1.6 m); bodyRig's scale maps that onto
    // the participant's measured eye height.
    private let authoredEye = SeatedLayout.authoredEyeHeight

    private var textSize: ReadingTextSize { appState.readingTextSize }
    private var readyCount: Int { steps.prefix { $0 != nil }.count }

    private var nextControlTitle: String {
        switch state {
        case .intro: return steps[0] == nil ? "Preparing…" : "START"
        case .walking: return "Walking…"
        case .atStop(let current) where panelContent != nil && !pickupInProgress:
            return current == StorePath.stops.count - 1 ? "FINISH" : "NEXT \u{2192}"
        default: return "Preparing…"
        }
    }

    private var nextControlIsEnabled: Bool {
        switch state {
        case .intro: return steps[0] != nil
        case .atStop: return panelContent != nil && !pickupInProgress
        case .walking: return false
        }
    }

    private var overlayMode: GroceryOverlayMode {
        switch state {
        case .intro:
            let progress = readyCount == steps.count ? "Your supermarket is ready."
                : "Preparing your supermarket\u{2026} stop \(min(readyCount + 1, steps.count)) of \(steps.count)"
            return .intro(progress: progress)
        case .walking(let next):
            let name = StorePath.stops[next].name
            if controlMode == .hands && motion.isWalkingLeg && motion.viewerSpeed < 0.05 && pushController.speed < 0.05 {
                return .status("Next: \(name) \u{00B7} push the cart to go", offerAutoMove: offerAutoMove)
            }
            return .status("Next: \(name)", offerAutoMove: false)
        case .atStop(let current):
            if let panelContent { return .panel(panelContent) }
            return .loading(title: StorePath.stops[current].name, stepNumber: current + 1, stepCount: StorePath.stops.count)
        }
    }

    /// Tallest the panel may be before it splits into pages: the space from
    /// `panelTopMaxDegrees` above eye level down to `overlayLowestDegrees`
    /// below it, minus the buttons and reading controls under the panel.
    /// How far the panel is: normal or "Move closer", and never behind the shelf at a stop.
    private var panelDistance: Float {
        let chosen = isCloser ? SeatedLayout.closerOverlayDistance : SeatedLayout.overlayDistance
        if case .atStop(let index) = state, StorePath.stops.indices.contains(index) {
            return min(chosen, StorePath.stops[index].panelDistance)
        }
        return chosen
    }

    private var maxPanelHeight: CGFloat {
        let distance = panelDistance
        let span = distance * (tan(degrees(SeatedLayout.panelTopMaxDegrees)) + tan(degrees(SeatedLayout.overlayLowestDegrees)))
        return CGFloat(span * SeatedLayout.pointsPerMetre) - SeatedLayout.panelToButtonsGap - SeatedLayout.controlsStackHeight
    }

    var body: some View {
        RealityView { content, attachments in
            // Normally already done in the window ("Preparing…"); a no-op then.
            await StoreAssets.shared.preload()
            do {
                try buildMixWallStore()
                try buildNPCs()
                try buildCart()
                buildVignette()
                buildFadeCover()
                try buildEnvironmentFill()
                content.add(environmentLight)
                rig.name = "SeatedRig"; bodyRig.name = "BodyRig"
                routeGuide.name = "RouteGuide"; world.addChild(routeGuide)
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
                // The MixWall store is a few merged zone meshes, so this stays far below the budget.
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
                print("[Scenario] Store build failed: \(error)")
                setupError = "The supermarket could not be loaded. Close the experience and try again."
            }
        } attachments: {
            Attachment(id: "ExperienceOverlay") {
                GroceryScenarioOverlay(
                    mode: overlayMode,
                    textSize: textSize,
                    isCloser: isCloser,
                    maxPanelHeight: maxPanelHeight,
                    nextTitle: nextControlTitle,
                    nextEnabled: nextControlIsEnabled,
                    onEnd: endControlTapped,
                    onNext: nextControlTapped,
                    isAutoMove: controlMode == .auto,
                    onAutoMove: switchToAutoMove,
                    onSmaller: { changeTextSize(textSize.smaller) },
                    onLarger: { changeTextSize(textSize.larger) },
                    onDistance: toggleDistance,
                    onSizeChange: { total, panel in
                        guard total > 0, abs(total - overlayHeight) > 1 || abs(panel - overlayPanelHeight) > 1 else { return }
                        overlayHeight = total; overlayPanelHeight = panel
                        positionOverlay()
                    }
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

    // MARK: - Reading comfort

    /// A−/A+: the whole panel rescales at once; kept for the session.
    private func changeTextSize(_ size: ReadingTextSize?) {
        pauseGripAfterButton()
        guard let size else { return }
        appState.readingTextSize = size
    }

    /// "Move closer" brings the panel from about 1.35 m to about 0.9 m.
    private func toggleDistance() {
        pauseGripAfterButton()
        isCloser.toggle()
        print("[Scenario] Panel distance: \(isCloser ? "closer" : "normal")")
        positionOverlay()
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

    private func entityCount(_ e: Entity) -> Int { 1 + e.children.reduce(0) { $0 + entityCount($1) } }

    // MARK: - The store (MixWall)

    /// The MixWall supermarket: its zones exactly as exported, indoor lights,
    /// a glow box for each stop's sign, the shelf items picks come from, and the cashier.
    private func buildMixWallStore() throws {
        world.name = "SupermarketWorld"
        let assets = StoreAssets.shared
        for name in AssetCatalog.storeZones {
            guard let zone = assets.zones[name] else { throw StoreError.missingZone(name) }
            let copy = zone.clone(recursive:true)
            if name == "Ceiling" || name == "Signs" {
                copy.components.set(DynamicLightShadowComponent(castsShadow:false))
            }
            world.addChild(copy)
        }
        // Even indoor light: a grid of soft point lights under the ceiling and one gentle sun for grounding shadows.
        for x in stride(from: Float(-12), through: 12, by: 6) {
            for z in stride(from: Float(-8), through: 8, by: 5.33) {
                let light = PointLight()
                light.light.intensity = 2600; light.light.attenuationRadius = 9
                light.light.color = UIColor(red:1,green:0.985,blue:0.96,alpha:1)
                light.position = [x, 3.6, z]; world.addChild(light)
            }
        }
        let sun = DirectionalLight(); sun.light.intensity = 1400
        sun.shadow = DirectionalLightComponent.Shadow(shadowProjection:.automatic(maximumDistance:12),depthBias:1)
        sun.light.color = UIColor(red:1,green:0.980,blue:0.955,alpha:1)
        sun.orientation = simd_quatf(angle:-Float.pi / Float(2),axis:[1,0,0]); world.addChild(sun)
        // Soft glow around the sign of the stop being walked to (shown by showRoute).
        var haloMaterial = UnlitMaterial(color:UIColor(red:0.55,green:0.90,blue:0.65,alpha:1))
        haloMaterial.blending = .transparent(opacity:.init(floatLiteral:0.30))
        for board in MixWallLayout.signBoards {
            let size = SIMD3<Float>(board.maxX - board.minX + 0.12, board.maxY - board.minY + 0.12, board.maxZ - board.minZ + 0.12)
            let halo = ModelEntity(mesh:.generateBox(size:size, cornerRadius:0.04), materials:[haloMaterial])
            halo.name = "SignHalo_\(board.name)"
            halo.position = [(board.minX + board.maxX) / 2, (board.minY + board.maxY) / 2, (board.minZ + board.maxZ) / 2]
            halo.isEnabled = false
            world.addChild(halo)
            signHalos[board.name] = halo
        }
        // The shelf items each stop's picks come from (taken out of the zone files).
        for (stop, anchors) in MixWallLayout.pickAnchors.enumerated() {
            for (index, anchor) in anchors.enumerated() {
                guard let spec = AssetCatalog.mixWallProduct(anchor.model),
                      let item = assets.instance(spec, named:"Anchor_\(stop)_\(index)") else { continue }
                let height = max(item.visualBounds(relativeTo:item).extents.y, 0.001)
                item.scale = SIMD3<Float>(repeating: anchor.height / height)
                item.orientation = anchor.orientation
                item.position = anchor.position
                products[item.name] = item
                world.addChild(item)
            }
        }
        let note = Market.text("* Demonstration products and prices",width:1.4,height:0.08,size:0.035,color:.darkGray)
        note.position = [13.3, 1.55, 3.0]; world.addChild(note)
        // The cashier stands by the till of the participant's lane.
        world.addChild(makeShopper(position:[0.0, 0, 4.7], name:"Cashier"))
    }

    private enum StoreError: Error { case missingZone(String) }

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

    /// At a stop the cart stays where it was (beside the participant once they turn
    /// to the shelf); when they walk on it swings back in front of them.
    private func updateCartParking(_ dt: Float) {
        if motion.cartIsParked {
            if cart.parent !== world { cart.setParent(world, preservingWorldTransform:true); cartReturn = nil }
            return
        }
        if cart.parent === world {
            cart.setParent(rig, preservingWorldTransform:true)
            // The parked cart is the cart's usual place turned about the participant: undo that turn.
            let q = cart.orientation
            var angle = 2 * atan2(q.imag.y, q.real)
            if angle > .pi { angle -= 2 * .pi }
            if angle < -.pi { angle += 2 * .pi }
            cartReturn = (angle, 0)
        }
        guard let swing = cartReturn else { return }
        let duration = max(0.35, abs(swing.angle) / degrees(150))
        let progress = min(1, swing.progress + dt / duration)
        let eased = progress * progress * (3 - 2 * progress)
        let turn = simd_quatf(angle: swing.angle * (1 - eased), axis: [0,1,0])
        let pivot = SIMD3<Float>(viewerEye.x, 0, viewerEye.z)
        cart.orientation = turn
        cart.position = pivot + turn.act(cartRestPosition() - pivot)
        cartReturn = progress >= 1 ? nil : (swing.angle, progress)
    }

    /// The cart's place in front of the seated participant (rig coordinates).
    private func cartRestPosition() -> SIMD3<Float> {
        var drop = SeatedLayout.cartHandleDropBelowEye, forward = SeatedLayout.cartHandleForwardFromEye
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-cart-in-view") { drop = 0.30; forward = 0.95 }
        #endif
        let handle = SIMD3<Float>(viewerEye.x, viewerEye.y - drop, viewerEye.z - forward)
        return handle - cartHandleLocal * cart.scale.x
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
        let handle = SIMD3<Float>(viewerEye.x, handleHeight, viewerEye.z - forward)
        if cart.parent !== world {                      // a parked cart stays where it is
            cart.scale = SIMD3<Float>(repeating:scale)
            cart.position = handle - cartHandleLocal * scale
        }
        if let cartHint {
            cartHint.position = handle + [0, 0.10, -0.12]
            cartHint.orientation = facing(from: cartHint.position)
        }
    }

    // MARK: - Moving the participant

    /// Moves the world so the participant sees the store from their place on
    /// the route. Height never changes and the horizon stays level.
    private func applyMotion() {
        let viewer = motion.viewer
        let turn = simd_quatf(angle:-viewer.yaw,axis:[0,1,0])
        world.orientation = turn
        world.position = -turn.act(SIMD3<Float>(viewer.position.x,0,viewer.position.y))
    }

    /// Plays a looping Mixamo animation (from Store/Anim_*.usdz) on a character.
    private func playCharacterAnimation(_ name: String, on character: Entity, loop: Bool = true) {
        guard let animation = StoreAssets.shared.animations[name] ?? character.availableAnimations.first else { return }
        // Animations target the loaded file's own root, inside the fitted holder.
        let target = character.children.first?.children.first ?? character
        target.playAnimation(loop ? animation.repeat() : animation, transitionDuration:0.3, startsPaused:false)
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

    /// Puts the panel straight ahead with its centre about 4° below eye level
    /// (its top never above `panelTopMaxDegrees`), and the buttons and reading
    /// controls directly under it, using the overlay's measured size.
    private func positionOverlay() {
        guard let overlay else { return }
        let metresPerPoint = 1 / SeatedLayout.pointsPerMetre
        let distance = panelDistance
        let panelHeight = Float(overlayPanelHeight) * metresPerPoint
        let totalHeight = Float(overlayHeight) * metresPerPoint
        var panelCentreY = -distance * tan(degrees(SeatedLayout.panelCentreDropDegrees))
        let topLimit = distance * tan(degrees(SeatedLayout.panelTopMaxDegrees))
        if panelCentreY + panelHeight / 2 > topLimit { panelCentreY = topLimit - panelHeight / 2 }
        let panelCentre = viewerEye + SIMD3<Float>(0, panelCentreY, -distance)
        let rotation = facing(from: panelCentre)
        // The attachment's origin is its centre; the panel is at its top.
        overlay.orientation = rotation
        overlay.position = panelCentre + rotation.act([0,1,0]) * (panelHeight / 2 - totalHeight / 2)
    }

    /// Yaw then pitch only (no roll), so the panel's +Z faces the eye and stays level.
    private func facing(from position: SIMD3<Float>) -> simd_quatf {
        let toEye = simd_normalize(viewerEye - position)
        let yaw = simd_quatf(angle: atan2(toEye.x, toEye.z), axis: [0,1,0])
        let pitch = simd_quatf(angle: -asin(toEye.y), axis: [1,0,0])
        return yaw * pitch
    }

    // MARK: - Sequencing and lifecycle

    /// Intro panel ("you are your digital replica") while all five stops are
    /// predicted in the background. START is available once stop 1 is ready;
    /// later stops keep generating while the participant moves.
    private func runIntro() {
        state = .intro
        generate()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-fade") { motion.turnStyle = .fade }
        let arguments = ProcessInfo.processInfo.arguments
        if let flag = arguments.firstIndex(of: "--preview-stop") {
            // `--preview-stop` (stop 1) or `--preview-stop N` (zero-based) jumps straight there.
            let index = arguments.indices.contains(flag+1) ? Int(arguments[flag+1]) ?? 0 : 0
            if let raw = arguments.firstIndex(of:"--preview-text-size").flatMap({ arguments.indices.contains($0+1) ? Int(arguments[$0+1]) : nil }),
               let size = ReadingTextSize(rawValue: raw) { appState.readingTextSize = size }
            if arguments.contains("--preview-closer") { isCloser = true }
            let previous = index == 0 ? StorePath.viewerStart : (StorePath.stops[index - 1].viewerPath.last ?? StorePath.viewerStart)
            motion.place(at: StorePath.stops[index], from: previous); applyMotion()
            arrive(at: index); return
        }
        debugAutoStart()
        #endif
    }

    private func generate() {
        generationTask?.cancel()
        print("[Scenario] Generation start")
        generationTask = Task { @MainActor in
            guard let profile = appState.persona else { setupError = "Generate a profile before entering the supermarket."; return }
            _ = await GroceryPredictor.generate(data: appState.participantData, profile: profile) { index, result in
                guard revision == appState.dataRevision, steps.indices.contains(index) else { return }
                steps[index] = result
            }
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
        print("[Scenario] Cart control mode: auto (switched with “Move automatically”)")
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
        switch state {
        case .intro where steps[0] != nil:
            beginLeg(to: 0)
        case .atStop(let current) where panelContent != nil && !pickupInProgress:
            if current == StorePath.stops.count - 1 {
                print("[Scenario] FINISH tapped — completing Grocery Shopping")
                close(completed:true)
            } else {
                beginLeg(to: current + 1)
            }
        default:
            print("[Scenario] NEXT ignored while preparing or moving")
        }
    }

    /// The participant moves along the next leg of StorePath; tick() advances
    /// it and calls arrive(at:) once they stand facing the shelf.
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
        showRoute(to: StorePath.stops[next])
        print("[Scenario] Moving to stop \(next + 1): \(StorePath.stops[next].name)")
        #if DEBUG
        debugEndWhileWalking(leg: next)
        #endif
    }

    /// Facing the shelf: wait for the prediction if needed, highlight the
    /// picked items, move them into the cart, then show the panel.
    private func arrive(at index: Int) {
        state = .atStop(index)
        hideRoute()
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
                while steps[index] == nil { try await Task.sleep(for:.milliseconds(100)) }
                try Task.checkCancellation()
                guard let result = steps[index] else { return }
                if result.isCheckout {
                    try await moveItemsToBelt()
                    for tick in 0..<60 {
                        setAllHighlightStrength(sin(Float(tick)/Float(59)*Float.pi))
                        try await Task.sleep(for:.milliseconds(32))
                    }
                    setAllHighlightStrength(0)
                } else {
                    try await pickItems(result.picks, atStop: index)
                }
                try Task.checkCancellation()
                panelContent = GroceryPanelContent(step: result, stepIndex: index, stepCount: StorePath.stops.count)
            } catch { }
            #if DEBUG
            debugAutoAdvance(from: index)
            #endif
        }
    }

    #if DEBUG
    /// The visionOS simulator cannot pinch attachment buttons, so these launch
    /// arguments press them: `--preview-autoplay` taps START, then NEXT/FINISH
    /// at every stop; `--preview-end-at N` taps END once the panel shows at
    /// zero-based stop N; `--preview-end-walking N` taps END 4 s into the walk
    /// to stop N; `--preview-text-size N` (0–3) sets the text size;
    /// `--preview-closer` moves the panel closer.
    private func debugAutoStart() {
        let arguments = ProcessInfo.processInfo.arguments
        if let flag = arguments.firstIndex(of:"--preview-text-size"), arguments.indices.contains(flag+1),
           let raw = Int(arguments[flag+1]), let size = ReadingTextSize(rawValue: raw) { appState.readingTextSize = size }
        if arguments.contains("--preview-closer") { isCloser = true }
        guard arguments.contains("--preview-autoplay") || arguments.contains("--preview-end-at") || arguments.contains("--preview-end-walking") else { return }
        Task { @MainActor in
            while steps[0] == nil { try? await Task.sleep(for:.milliseconds(200)) }
            try? await Task.sleep(for:.seconds(4))
            if state == .intro { nextControlTapped() }
        }
    }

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
            } else if controlMode == .hands && motion.isWalkingLeg && !offerAutoMove && now - lastMovementTime > SeatedLayout.autoMoveOfferSeconds {
                offerAutoMove = true
            }
            if motion.isFinished { arrive(at: leg) }
        }
        applyMotion()
        updateCartParking(dt)
        spinCartWheels(dt)
        updateFadeCover(motion.fadeOpacity)
        animateShoppers()
        animateRouteGuide(dt)
        // Outlines on picked items breathe gently (no flashing).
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
    /// trolley-pusher, 5 staff restocking. Walkers step aside from the participant.
    private func animateShoppers() {
        let reactionRadius: Float = 2.5
        let participant = motion.viewer.position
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
            let distance = simd_distance(FloorPoint(shopper.position.x, shopper.position.z), participant)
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

    // MARK: - Showing the way

    /// Soft green chevrons on the floor along the route to the next stop only,
    /// and a halo on that stop's hanging sign. Calm: they fade, never flash.
    private func showRoute(to stop: StoreStop) {
        routeGuide.children.removeAll()
        var previous = motion.viewer.position
        var material = UnlitMaterial(color:Market.green)
        material.blending = .transparent(opacity:.init(floatLiteral:0.6))
        var carried: Float = 1.2
        for point in stop.viewerPath {
            let segment = point - previous
            let length = simd_length(segment)
            guard length > 0.01 else { continue }
            let direction = segment / length
            let yaw = atan2(-direction.x, -direction.y)
            var along = carried
            while along < length - 0.3 {
                let spot = previous + direction * along
                routeGuide.addChild(chevron(at: spot, yaw: yaw, material: material))
                along += 0.9
            }
            carried = max(0.2, along - length)
            previous = point
        }
        routeGuideOpacity = 0
        routeGuideTarget = 1
        setRouteGuideOpacity(0)
        for (label, halo) in signHalos { halo.isEnabled = label == stop.sign }
    }

    private func hideRoute() {
        routeGuideTarget = 0
        for halo in signHalos.values { halo.isEnabled = false }
    }

    private func chevron(at spot: FloorPoint, yaw: Float, material: UnlitMaterial) -> Entity {
        let root = Entity(); root.name = "RouteChevron"
        root.position = [spot.x, 0.012, spot.y]
        root.orientation = simd_quatf(angle:yaw,axis:[0,1,0])
        for side: Float in [-1,1] {
            let arm = ModelEntity(mesh:.generateBox(size:[0.06,0.004,0.24],cornerRadius:0.002),materials:[material])
            arm.position = [side*0.075,0,0.03]
            arm.orientation = simd_quatf(angle:side*degrees(40),axis:[0,1,0])
            root.addChild(arm)
        }
        return root
    }

    private func animateRouteGuide(_ dt: Float) {
        guard abs(routeGuideOpacity - routeGuideTarget) > 0.005 else { return }
        routeGuideOpacity += (routeGuideTarget - routeGuideOpacity) * min(1, dt * 3)
        setRouteGuideOpacity(routeGuideOpacity)
        if routeGuideTarget == 0 && routeGuideOpacity < 0.01 { routeGuide.children.removeAll() }
    }

    private func setRouteGuideOpacity(_ opacity: Float) {
        var material = UnlitMaterial(color:Market.green)
        material.blending = .transparent(opacity:.init(floatLiteral:0.6 * opacity))
        forEachModel(in: routeGuide) { $0.components[ModelComponent.self]?.materials = [material] }
    }

    // MARK: - Picking, in first person

    /// The shelf spots each stop's picked items come from (the first few
    /// products on the shelf at eye level, or the display's hero items).
    private func pickAnchors(atStop stop: Int) -> [String] {
        guard MixWallLayout.pickAnchors.indices.contains(stop) else { return [] }
        return MixWallLayout.pickAnchors[stop].indices.map { "Anchor_\(stop)_\($0)" }
    }

    /// "Your" picks glow soft green on the shelf for about a second, then
    /// each one arcs into the participant's cart, one after another.
    private func pickItems(_ picks: [GroceryPick], atStop stop: Int) async throws {
        let anchors = pickAnchors(atStop: stop)
        var items: [Entity] = []
        for (index, pick) in picks.enumerated() {
            let item = productVisual(pick.product)
            item.name = "BasketProduct_\(stop)_\(index)"
            world.addChild(item)
            if anchors.indices.contains(index), let source = products[anchors[index]] {
                item.setPosition(source.position(relativeTo:world), relativeTo:world)
                source.setScale(.init(repeating:0.001), relativeTo:source.parent)
                collectedNames.insert(anchors[index])
            }
            let outline = "PickOutline_\(stop)_\(index)"
            outlineNames.insert(outline)
            addOutline(to: item, name: outline, color: Market.green)
            items.append(item)
        }
        try await Task.sleep(for:.milliseconds(1000))
        for name in outlineNames { removeOutline(named:name) }
        outlineNames.removeAll()
        for item in items {
            try await arc(item, to: nextCartSlot(for: item), scale: cart.scale.x, duration: 0.8)
            item.setParent(cartBasket, preservingWorldTransform:true)
            collectedItems.append(item)
            try await Task.sleep(for:.milliseconds(120))
        }
    }

    /// The product's 3D model if it has been added, otherwise a simple shape
    /// in its colour. Either way the panel shows the product's real name.
    private func productVisual(_ product: GroceryProduct) -> Entity {
        if let name = AssetCatalog.productModels[product.id], let spec = AssetCatalog.mixWallProduct(name),
           let instance = StoreAssets.shared.instance(spec, named: product.id) {
            return instance
        }
        let color = UIColor(red:CGFloat(product.color.x),green:CGFloat(product.color.y),blue:CGFloat(product.color.z),alpha:1)
        let material = Market.material(color,roughness:0.45)
        func shape(_ mesh: MeshResource, lift: Float) -> Entity {
            let root = Entity()
            let body = ModelEntity(mesh:mesh,materials:[material]); body.position.y = lift
            root.addChild(body)
            return root
        }
        switch product.shape {
        case .round: return shape(.generateSphere(radius:0.045), lift:0.045)
        case .bunch:
            let root = Entity()
            for offset: Float in [-0.025,0,0.025] {
                let finger = ModelEntity(mesh:.generateCylinder(height:0.16,radius:0.018),materials:[material])
                finger.position = [offset,0.02,0]; finger.orientation = simd_quatf(angle:.pi/2,axis:[0,0,1]); root.addChild(finger)
            }
            return root
        case .leafy: return shape(.generateSphere(radius:0.065), lift:0.06)
        case .carton: return shape(.generateBox(size:[0.07,0.20,0.07]), lift:0.10)
        case .tub: return shape(.generateCylinder(height:0.08,radius:0.05), lift:0.04)
        case .block: return shape(.generateBox(size:[0.10,0.05,0.08],cornerRadius:0.008), lift:0.025)
        case .bottle: return shape(.generateCylinder(height:0.22,radius:0.035), lift:0.11)
        case .box: return shape(.generateBox(size:[0.12,0.16,0.05]), lift:0.08)
        case .can: return shape(.generateCylinder(height:0.12,radius:0.033), lift:0.06)
        case .bag: return shape(.generateBox(size:[0.14,0.18,0.05],cornerRadius:0.02), lift:0.09)
        case .jar: return shape(.generateCylinder(height:0.11,radius:0.045), lift:0.055)
        case .tray: return shape(.generateBox(size:[0.20,0.06,0.10],cornerRadius:0.01), lift:0.03)
        case .pack: return shape(.generateBox(size:[0.15,0.06,0.10],cornerRadius:0.01), lift:0.03)
        }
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

    /// Checkout: the items go from the cart onto the belt of the lane in front.
    private func moveItemsToBelt() async throws {
        // Two neat rows along the belt, starting at the end nearest the participant.
        let perRow = 6
        let spacing = (MixWallLayout.beltEndZ - MixWallLayout.beltStartZ) / Float(perRow - 1)
        for (index, item) in collectedItems.enumerated() {
            item.setParent(world, preservingWorldTransform:true)
            let lift = -item.visualBounds(relativeTo:item).min.y * item.scale(relativeTo:world).y / max(item.scale.y, 0.0001)
            let row = Float(index / perRow % 2) * 0.2 - 0.1
            let target = SIMD3<Float>(MixWallLayout.beltCentreX + row, MixWallLayout.beltTop + lift,
                                      MixWallLayout.beltStartZ + Float(index % perRow) * spacing)
            try await arc(item, to: target, scale: item.scale(relativeTo:world).x, height: 0.3, duration: 0.6)
            try await Task.sleep(for:.milliseconds(80))
        }
    }

    // MARK: - Product highlight (a golden duplicate outline, not a recolour)

    private func addOutline(to product: Entity, name: String, color: UIColor = Market.gold) {
        removeOutline(named: name)
        let outline = product.clone(recursive:true)
        outline.name = name
        outline.scale = product.scale * 1.08
        var gold = Market.material(color, glow:0.4)
        gold.blending = .transparent(opacity:.init(floatLiteral:0.16))
        forEachModel(in: outline) { part in
            guard var model = part.components[ModelComponent.self] else { return }
            model.materials = Array(repeating: gold, count: model.materials.count)
            part.components[ModelComponent.self] = model
        }
        product.parent?.addChild(outline)
        outline.setPosition(product.position(relativeTo: product.parent), relativeTo: product.parent)
        let glow = PointLight(); glow.light.color = color; glow.light.intensity = 120; glow.light.attenuationRadius = 0.8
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
