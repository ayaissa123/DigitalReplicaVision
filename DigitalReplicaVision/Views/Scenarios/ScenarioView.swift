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
//  five explanations on-device; each appears as a small floating speech
//  bubble near the selected products, instead of a large blocking panel.
//
//  Deliberate departures from a literal transcription of the design spec,
//  kept consistent with conventions this file already established:
//   - World space has Y=0 at the floor, ~1.6m eye height. Any head-relative
//     offset (e.g. hands, HUD) is translated by +1.6m before use, the same
//     convention the previous hand positions already relied on.
//   - Speech bubbles face the participant via RealityKit's BillboardComponent
//     rather than manually recomputing rotation each tick.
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
//   - Stage 3 added SceneAudio: a self-contained AVAudioEngine wrapper
//     (footsteps, grab/place, checkout beeps, ambience, a distance-attenuated
//     fridge hum via AVAudioEnvironmentNode, trolley-wheel squeak while
//     walking) synthesised in-memory from sine tones and filtered noise —
//     there are no bundled audio files in this project. Every engine call is
//     guarded so a failure degrades to silence, never a crash.
//

import SwiftUI
import RealityKit
import FoundationModels
import RealityKitContent
import UIKit
import AVFoundation

// MARK: - Scenario menu (2D window)

struct ScenariosMenuView: View {

    @EnvironmentObject var appState: AppState
    @Environment(\.openImmersiveSpace) var openImmersiveSpace
    @Environment(\.dismissWindow) private var dismissWindow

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

                            ScenarioCard(scenario: .groceryShopping) {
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

/// The primary scenario controls are SwiftUI attachments so their Buttons
/// receive pinch events directly instead of relying on a 3D entity hit-test.
private struct GroceryScenarioControls: View {
    let nextTitle: String
    let nextEnabled: Bool
    let onEnd: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            Button(action: onEnd) {
                Text("END")
                    .font(.system(size: 28, weight: .bold))
                    .frame(width: 210, height: 62)
                    .foregroundStyle(.white)
                    .background(Color(red: 0.75, green: 0.15, blue: 0.15), in: RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)

            Button(action: onNext) {
                Text(nextTitle)
                    .font(.system(size: 28, weight: .bold))
                    .frame(width: 250, height: 62)
                    .foregroundStyle(.white)
                    .background(Color(red: 0.0, green: 0.510, blue: 0.282), in: RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)
            .disabled(!nextEnabled)
            .opacity(nextEnabled ? 1 : 0.55)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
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

// MARK: - Audio (Stage 3)
//
// Everything here is programmatically synthesised (sine tones, filtered
// noise bursts) rather than bundled audio files — there is no audio asset
// pipeline in this project. AVAudioEngine is used directly rather than
// RealityKit's file-backed spatial audio components, since those expect an
// AudioFileResource and there's no straightforward in-memory-PCM path onto
// them; an AVAudioEnvironmentNode gives the same distance-based spatial
// falloff for the fridge hum using only in-memory buffers. Every engine call
// is wrapped so a failure (no audio hardware, session conflicts) leaves the
// rest of the experience running silently rather than crashing anything.
@MainActor
private final class SceneAudio {
    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private let ambiencePlayer = AVAudioPlayerNode()
    private let musicPlayer = AVAudioPlayerNode()
    private let fridgePlayer = AVAudioPlayerNode()
    private let trolleyPlayer = AVAudioPlayerNode()
    private let effectPlayer = AVAudioPlayerNode()
    private var isAvailable = false

    private var footstepBuffer: AVAudioPCMBuffer?
    private var grabBuffer: AVAudioPCMBuffer?
    private var placeBuffer: AVAudioPCMBuffer?
    private var beepBuffer: AVAudioPCMBuffer?
    private var ambienceBuffer: AVAudioPCMBuffer?
    private var musicBuffer: AVAudioPCMBuffer?
    private var fridgeBuffer: AVAudioPCMBuffer?
    private var trolleyBuffer: AVAudioPCMBuffer?

    // Text-to-speech is entirely separate from the AVAudioEngine graph above
    // (it manages its own audio session) — it works even if that engine
    // failed to start, so nothing here gates it behind `isAvailable`.
    private let speechSynthesizer = AVSpeechSynthesizer()
    // Generic, unbranded PA lines — same care taken elsewhere in this app
    // not to invent a specific store's identity.
    private let paAnnouncements = [
        "Attention shoppers: today's specials are on the end of aisle three.",
        "Cleaning staff, please proceed to aisle five.",
        "The store will begin closing in one hour.",
        "Thank you for shopping with us today."
    ]

    // Dairy zone's local z (see buildDairy()) — the fridge hum's perceived
    // distance is computed from how far the scene has walked past it.
    private let dairyLocalZ: Float = -14.5

    func start() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate:44100, channels:1) else {
            print("[Scenario] Audio unavailable: could not create format")
            return
        }
        footstepBuffer = Self.noiseBurst(duration:0.08, format:format)
        grabBuffer = Self.tone(frequency:800, duration:0.04, format:format, amplitude:0.5)
        placeBuffer = Self.tone(frequency:80, duration:0.12, format:format, amplitude:0.6)
        beepBuffer = Self.beepPair(format:format)
        ambienceBuffer = Self.ambienceLoop(format:format, duration:4)
        musicBuffer = Self.muzakLoop(format:format, duration:8)
        fridgeBuffer = Self.hum(frequency:100, duration:3, format:format, amplitude:0.05)
        trolleyBuffer = Self.noiseBurst(duration:0.05, format:format)

        engine.attach(environment)
        engine.attach(ambiencePlayer); engine.attach(musicPlayer); engine.attach(fridgePlayer); engine.attach(trolleyPlayer); engine.attach(effectPlayer)
        engine.connect(environment, to:engine.mainMixerNode, format:format)
        engine.connect(ambiencePlayer, to:environment, format:format)
        engine.connect(musicPlayer, to:environment, format:format)
        engine.connect(fridgePlayer, to:environment, format:format)
        engine.connect(trolleyPlayer, to:environment, format:format)
        engine.connect(effectPlayer, to:environment, format:format)
        environment.listenerPosition = AVAudio3DPoint(x:0,y:0,z:0)
        environment.reverbParameters.enable = false
        environment.distanceAttenuationParameters.referenceDistance = 1
        environment.distanceAttenuationParameters.maximumDistance = 20
        environment.distanceAttenuationParameters.rolloffFactor = 1.2

        do {
            try engine.start()
            isAvailable = true
            print("[Scenario] Audio engine started")
            effectPlayer.volume = 0.35
            trolleyPlayer.volume = 0.3
            if let ambienceBuffer {
                ambiencePlayer.volume = 0.5
                ambiencePlayer.scheduleBuffer(ambienceBuffer, at:nil, options:[.loops])
                ambiencePlayer.play()
            }
            if let musicBuffer {
                musicPlayer.volume = 0.06
                musicPlayer.scheduleBuffer(musicBuffer, at:nil, options:[.loops])
                musicPlayer.play()
            }
            if let fridgeBuffer {
                fridgePlayer.volume = 0.6
                fridgePlayer.position = AVAudio3DPoint(x:-1.7,y:0,z:dairyLocalZ)
                fridgePlayer.scheduleBuffer(fridgeBuffer, at:nil, options:[.loops])
                fridgePlayer.play()
            }
        } catch {
            isAvailable = false
            print("[Scenario] Audio unavailable: \(error)")
        }
    }

    func updateFridgeDistance(sceneZ: Float) {
        guard isAvailable else { return }
        fridgePlayer.position = AVAudio3DPoint(x:-1.7,y:0,z:dairyLocalZ+sceneZ)
    }

    func setTrolleySqueaking(_ active: Bool) {
        guard isAvailable else { return }
        if active {
            guard !trolleyPlayer.isPlaying, let trolleyBuffer else { return }
            trolleyPlayer.scheduleBuffer(trolleyBuffer, at:nil, options:[.loops])
            trolleyPlayer.play()
        } else if trolleyPlayer.isPlaying {
            trolleyPlayer.stop()
        }
    }

    func playFootstep() { play(footstepBuffer) }
    func playGrab() { play(grabBuffer) }
    func playPlace() { play(placeBuffer) }
    func playCheckoutBeep() { play(beepBuffer) }

    private func play(_ buffer: AVAudioPCMBuffer?) {
        guard isAvailable, let buffer else { return }
        effectPlayer.scheduleBuffer(buffer, at:nil)
        if !effectPlayer.isPlaying { effectPlayer.play() }
    }

    /// Speaks the replica's reasoning aloud, synced to when its speech
    /// bubble appears — Section 7's actual point ("explains its reasoning
    /// aloud"), not just background sound. AVSpeechSynthesizer queues
    /// utterances rather than overlapping them, so this and an in-flight PA
    /// announcement never talk over each other — the new line just waits.
    func speakReasoning(_ text: String) {
        let utterance = AVSpeechUtterance(string:text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        utterance.volume = 0.85
        speechSynthesizer.speak(utterance)
    }

    /// Disabled after on-device feedback that the audio was "so annoying" —
    /// a synthesized voice randomly cutting in between the actual reasoning
    /// lines was the most likely culprit, so it's turned off rather than
    /// just made quieter. Left in place (as a no-op) instead of deleted so
    /// it's a one-line change to bring back if wanted later.
    func maybeSpeakAnnouncement() {
        // Intentionally does nothing — see comment above.
    }

    func stopSpeaking() {
        speechSynthesizer.stopSpeaking(at:.immediate)
    }

    func stopAll() {
        stopSpeaking()
        guard isAvailable else { return }
        ambiencePlayer.stop(); musicPlayer.stop(); fridgePlayer.stop(); trolleyPlayer.stop(); effectPlayer.stop()
        engine.stop()
        isAvailable = false
        print("[Scenario] Audio engine stopped")
    }

    // MARK: - Synthesis (sine tones / filtered noise, no bundled files)

    private static func makeBuffer(seconds: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(max(1, seconds*format.sampleRate))
        guard let buffer = AVAudioPCMBuffer(pcmFormat:format, frameCapacity:frameCount) else { return nil }
        buffer.frameLength = frameCount
        return buffer
    }

    private static func tone(frequency: Double, duration: Double, format: AVAudioFormat, amplitude: Float) -> AVAudioPCMBuffer? {
        guard let buffer = makeBuffer(seconds:duration, format:format), let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        for i in 0..<count {
            let t = Double(i) / format.sampleRate
            let fade = Double(min(i, count-1-i)) / Double(max(1, format.sampleRate*0.005))
            let envelope = Float(min(1, max(0, fade)))
            data[i] = Float(sin(2*Double.pi*frequency*t)) * amplitude * envelope
        }
        return buffer
    }

    private static func hum(frequency: Double, duration: Double, format: AVAudioFormat, amplitude: Float) -> AVAudioPCMBuffer? {
        guard let buffer = makeBuffer(seconds:duration, format:format), let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        for i in 0..<count {
            let t = Double(i) / format.sampleRate
            data[i] = Float(sin(2*Double.pi*frequency*t) + 0.4*sin(2*Double.pi*frequency*2*t)) * amplitude
        }
        return buffer
    }

    /// A short, gently low-pass-filtered noise burst — an inexpensive stand-in
    /// for true pink noise (which needs a proper 1/f filter bank), close
    /// enough for a subtle footstep/wheel-squeak at this volume.
    private static func noiseBurst(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let buffer = makeBuffer(seconds:duration, format:format), let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        var previous: Float = 0
        for i in 0..<count {
            let raw = Float.random(in:-1...1)
            let filtered = previous*Float(0.7) + raw*Float(0.3)
            previous = filtered
            let envelope = Float(1) - Float(i)/Float(max(1,count-1))
            data[i] = filtered * envelope * Float(0.35)
        }
        return buffer
    }

    private static func beepPair(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let toneDuration = 0.1, gap = 0.15
        guard let buffer = makeBuffer(seconds:toneDuration*2+gap, format:format), let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        let toneFrames = Int(toneDuration*format.sampleRate)
        let gapEnd = toneFrames + Int(gap*format.sampleRate)
        for i in 0..<count {
            let t = Double(i) / format.sampleRate
            data[i] = (i < toneFrames || i >= gapEnd) ? Float(sin(2*Double.pi*1200*t)) * Float(0.4) : 0
        }
        return buffer
    }

    private static func ambienceLoop(format: AVAudioFormat, duration: Double) -> AVAudioPCMBuffer? {
        guard let buffer = makeBuffer(seconds:duration, format:format), let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        for i in 0..<count {
            let t = Double(i) / format.sampleRate
            let hvacHum = sin(2*Double.pi*100*t)*0.5 + sin(2*Double.pi*60*t)*0.3
            let murmur = Double.random(in:-1...1) * 0.05
            data[i] = Float(hvacHum*0.02 + murmur*0.02) // roughly -30dB overall
        }
        return buffer
    }

    /// A soft, slow pentatonic arpeggio at very low volume — not real music,
    /// but a genuine attempt at "background muzak" using only synthesis
    /// (there's no licensed/bundled music in this project, same constraint
    /// as everywhere else audio or texture assets came up).
    private static func muzakLoop(format: AVAudioFormat, duration: Double) -> AVAudioPCMBuffer? {
        guard let buffer = makeBuffer(seconds:duration, format:format), let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        let notes = [261.63, 293.66, 329.63, 392.00, 440.00] // C D E G A — a C major pentatonic
        let noteDuration = duration / Double(notes.count)
        for i in 0..<count {
            let t = Double(i) / format.sampleRate
            let noteIndex = min(notes.count-1, Int(t / noteDuration))
            let freq = notes[noteIndex]
            let localT = t.truncatingRemainder(dividingBy:noteDuration)
            let envelope = sin(Double.pi * min(1, localT/noteDuration)) // smooth in/out per note
            data[i] = Float(sin(2*Double.pi*freq*t) * envelope * 0.06)
        }
        return buffer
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

    // The world moves for short, guided virtual travel; the trolley stays in
    // the foreground as a non-interactive visual anchor.
    @State private var world = Entity()
    @State private var environmentLight = Entity()
    @State private var pickupInProgress = false
    @State private var lastTick: TimeInterval = 0
    @State private var collectedNames = Set<String>()
    @State private var basketMaterials: [String: [any RealityKit.Material]] = [:]
    @State private var trolley = Entity()
    @State private var basket = Entity()
    @State private var itemCounter = Entity()
    @State private var leftHand = Entity()
    @State private var rightHand = Entity()
    @State private var fingers: [Entity] = []
    @State private var shoppers: [Entity] = []
    @State private var doors: [Entity] = []
    @State private var titleCard = Entity()
    @State private var bubble = Entity()
    // Deliberately head-anchored, unlike everything else in this view: a
    // comfort vignette only works if it stays centred in your actual vision
    // as you look around, which is the opposite of how the hands/trolley/HUD
    // are meant to behave (fixed in world space, like your own body).
    @State private var vignette = Entity()
    @State private var vignetteOpacity: Float = 0
    @State private var products: [String: ModelEntity] = [:]
    @State private var originalColors: [String: UIColor] = [:]
    @State private var outlineNames = Set<String>()

    @State private var timer: Timer?
    @State private var actionTask: Task<Void, Never>?
    @State private var generationTask: Task<Void, Never>?

    @State private var walkPhase: Float = 0
    @State private var isWalking: Bool = false
    @State private var sceneZ: Float = -2
    @State private var transitionStart: TimeInterval = 0
    @State private var startZ: Float = -2
    @State private var targetZ: Float = -2
    @State private var travelDuration: Float = 2
    @State private var clockTime: Float = 0
    @State private var audio = SceneAudio()
    @State private var lastFootstepTick: Float = -1

    @State private var state = ExperienceState.cutscene
    @State private var steps: [ScenarioStep] = []
    @State private var step = 0
    @State private var sceneReady = false
    @State private var setupError: String?
    @State private var revision: UUID?

    private enum ExperienceState: Equatable { case cutscene, generating, walking, atShelf(Int), endScreen }

    // This file's world space has Y=0 at the floor and a ~1.6m eye height
    // (the previous panel sat at y:1.68). Any head-relative offset from the
    // design spec is translated by that eye height before use here.
    private let eyeHeight: Float = 1.6
    private let leftRest = SIMD3<Float>(-0.22, 1.6 - 0.44, -0.58)
    private let rightRest = SIMD3<Float>(0.22, 1.6 - 0.44, -0.58)
    private let reachPosition = SIMD3<Float>(0.18, 1.6 - 0.18, -0.78)
    private let bubbleFallback = SIMD3<Float>(0, 1.55, -1.4)

    // Step -> how far (metres) the scene has moved forward from the entrance
    // by the time that step's zone is reached. Zone anchors sit at local
    // z ~= -offset so they land near the fixed viewer position once reached.
    // With 10 zones now (entrance/produce/bakery/dairy/frozen/snacks/
    // household/beverages/personal care/health/checkout), only the 5 that
    // carry an AI step need an offset here — the other 4 are pass-through.
    private let stepOffsets: [Float] = [7, 15, 23, 31, 41.3]
    private let walkSpeed: Float = 2.4

    private var nextControlTitle: String {
        guard !steps.isEmpty else { return "Preparing…" }
        guard case .atShelf(let current) = state else { return "Preparing…" }
        return current == steps.count - 1 ? "FINISH" : "NEXT →"
    }

    private var nextControlIsEnabled: Bool {
        guard !steps.isEmpty, !pickupInProgress else { return false }
        guard case .atShelf = state else { return false }
        return true
    }

    var body: some View {
        RealityView { content, attachments in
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
                try buildTrolley()
                buildItemCounter()
                leftHand = makeHand(left:true)
                rightHand = makeHand(left:false)
                leftHand.position = leftRest; rightHand.position = rightRest
                bubble.name = "SpeechBubble"; bubble.components.set(BillboardComponent())
                titleCard.name = "TitleCard"; titleCard.position = [0, eyeHeight + 0.1, -1.3]
                buildVignette()
                try buildEnvironmentFill()
                content.add(environmentLight)
                world.position = [0,0,sceneZ]
                content.add(world); content.add(trolley)
                content.add(leftHand); content.add(rightHand)
                content.add(bubble); content.add(titleCard)
                content.add(vignette)
                if let controls = attachments.entity(for: "ExperienceControls") {
                    controls.name = "ExperienceControls"
                    controls.position = [0, 1.22, -1.55]
                    // Attachments are already sized in metres from their SwiftUI
                    // point size; scaling them down made the controls invisible.
                    content.add(controls)
                }
                let count = [world,trolley,leftHand,rightHand,bubble].reduce(0) { $0 + entityCount($1) }
                print("[Scenario] Store entity count: \(count)")
                // Raised from 900: 4 more shelf-based zones (~40 named
                // products each) were added in the Section 4 store expansion.
                assert(count < 1400,"Supermarket exceeds entity budget: \(count)")
                sceneReady = true
            } catch {
                setupError = "The supermarket could not be loaded. Close the experience and try again."
            }
        } attachments: {
            Attachment(id: "ExperienceControls") {
                GroceryScenarioControls(
                    nextTitle: nextControlTitle,
                    nextEnabled: nextControlIsEnabled,
                    onEnd: endControlTapped,
                    onNext: nextControlTapped
                )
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
            startTimer(); audio.start(); runCutscene()
        }
        .onChange(of: appState.dataRevision) { _, _ in close(completed:false) }
        .onDisappear { stop() }
    }

    /// Diffuse indoor fill lights vertical and downward-facing surfaces as well as the floor.
    private func buildEnvironmentFill() throws {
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
        func receive(_ entity: Entity) {
            if entity.components[ModelComponent.self] != nil {
                entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight:environmentLight))
            }
            for child in entity.children { receive(child) }
        }
        for entity in [world,trolley,leftHand,rightHand] { receive(entity) }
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
        let note = Market.text("* Demonstration products and prices",width:1.4,height:0.08,size:0.035,color:.darkGray)
        note.position = [1.2,1.8,0]; world.addChild(note)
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
        world.addChild(try primary.entity("PorcelainPrimary",materials:[Market.material(primaryColor,roughness:0.28,texture:ProceduralTexture.speckle(base:primaryColor))]))
        world.addChild(try secondary.entity("PorcelainSecondary",materials:[Market.material(secondaryColor,roughness:0.28,texture:ProceduralTexture.speckle(base:secondaryColor))]))
        let tiled: [(String,StoreMesh,UIColor,Bool,Float)] = [
            ("TileGrout",grout,UIColor(red:0.55,green:0.55,blue:0.52,alpha:1),false,0.9),
            ("CeilingPanels",ceiling,UIColor(red:0.968,green:0.968,blue:0.965,alpha:1),false,0.8),
            ("CeilingChannels",channels,UIColor(red:0.88,green:0.88,blue:0.88,alpha:1),false,0.7)]
        for (name,mesh,color,metal,rough) in tiled {
            let structure = try mesh.entity(name,materials:[Market.material(color,metallic:metal,roughness:rough)])
            if name == "CeilingPanels" || name == "CeilingChannels" {
                structure.components.set(DynamicLightShadowComponent(castsShadow:false))
            }
            world.addChild(structure)
        }
        world.addChild(try tubes.entity("FluorescentTubes",materials:[Market.material(.white,metallic:true,glow:2.6)]))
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
        world.addChild(Market.box("BackWall",[15.6,4.5,0.05],[0,2.25,1.2-roomLength],UIColor(red:0.945,green:0.940,blue:0.932,alpha:1)))
        let wallColor = UIColor(red:0.938,green:0.935,blue:0.928,alpha:1)
        world.addChild(Market.box("LeftWall",[0.05,4.5,roomLength],[-7.8,2.25,roomCenterZ],wallColor))
        world.addChild(Market.box("RightWall",[0.05,4.5,roomLength],[7.8,2.25,roomCenterZ],wallColor))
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
        world.addChild(try caseFrame.entity("ProduceCase",materials:[Market.material(UIColor(white:0.85,alpha:1))]))
        world.addChild(Market.box("ProduceLiner",[1.8,0.02,3.3],[-1.05,0.96,z],UIColor(red:0.24,green:0.55,blue:0.22,alpha:1)))
        world.addChild(Market.box("MistPlane",[1.8,0.01,3.3],[-1.05,1.5,z],UIColor(white:1,alpha:0.12)))

        func pile(_ name: String, colors: [UIColor], count: Int, radius: Float, spreadZ: Float, xBase: Float) throws {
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
        try pile("AppleDisplay", colors:[UIColor(red:0.85,green:0.12,blue:0.10,alpha:1),UIColor(red:0.20,green:0.72,blue:0.18,alpha:1)], count:11, radius:0.06, spreadZ:-1.4, xBase:-1.85)
        try pile("OrangeDisplay", colors:[UIColor(red:0.95,green:0.52,blue:0.08,alpha:1)], count:10, radius:0.065, spreadZ:-0.5, xBase:-1.85)
        try pile("TomatoDisplay", colors:[UIColor(red:0.88,green:0.15,blue:0.10,alpha:1)], count:9, radius:0.04, spreadZ:0.4, xBase:-1.85)
        try pile("BroccoliDisplay", colors:[UIColor(red:0.15,green:0.55,blue:0.15,alpha:1)], count:6, radius:0.07, spreadZ:1.2, xBase:-1.85)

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
        let appleColor = UIColor(red:0.85,green:0.12,blue:0.10,alpha:1)
        let apple = ModelEntity(mesh:.generateSphere(radius:0.062), materials:[Market.material(appleColor)])
        apple.name = "HeroProduct_0_Apple"; apple.position = [-1.7,1.14,z-1.35]
        products[apple.name] = apple; originalColors[apple.name] = appleColor
        world.addChild(apple)

        let orangeColor = UIColor(red:0.95,green:0.52,blue:0.08,alpha:1)
        let orange = ModelEntity(mesh:.generateSphere(radius:0.065), materials:[Market.material(orangeColor)])
        orange.name = "HeroProduct_0_Orange"; orange.position = [-1.7,1.14,z-0.45]
        products[orange.name] = orange; originalColors[orange.name] = orangeColor
        world.addChild(orange)

        let bananaColor = UIColor(red:0.98,green:0.88,blue:0.10,alpha:1)
        let banana = ModelEntity(mesh:.generateCylinder(height:0.16,radius:0.022), materials:[Market.material(bananaColor)])
        banana.name = "HeroProduct_0_Banana"; banana.position = [-1.7,1.06,z-1.85]
        products[banana.name] = banana; originalColors[banana.name] = bananaColor
        world.addChild(banana)

        for child in world.children where !previous.contains(child.id) { child.position.x -= 0.65 }
        try buildAisleSign("FRESH PRODUCE", x:0, z:z)
    }

    // MARK: - Dairy (Step 1 hero: a milk carton)

    private func buildDairy() throws {
        let z: Float = -14.5
        var cabinet = StoreMesh()
        cabinet.box([0.06,2.4,0.5],at:[-1.85,1.2,z-1.1]); cabinet.box([0.06,2.4,0.5],at:[-1.85,1.2,z+1.1])
        cabinet.box([1.9,2.4,0.02],at:[-1.85,1.2,z])
        world.addChild(try cabinet.entity("DairyCabinetFrame",materials:[Market.material(UIColor(white:0.82,alpha:1))]))
        var glass = Market.material(UIColor(red:0.85,green:0.93,blue:0.96,alpha:1), roughness:0.2)
        glass.blending = .transparent(opacity: .init(floatLiteral:0.22))
        let door = ModelEntity(mesh:.generateBox(size:[1.85,2.3,0.02]), materials:[glass])
        door.position = [-1.83,1.2,z]; world.addChild(door)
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
                if type == 0 { items.box([0.07,0.22,0.07],at:[x,y+0.11,z],material:0) }
                else if type == 1 { items.cylinder(radius:0.045,height:0.09,at:[x,y+0.045,z],material:1) }
                else { items.box([0.09,0.05,0.09],at:[x,y+0.025,z],material:2) }
            }
            world.addChild(try items.entity("DairyItems\(board)",materials: colors.map { Market.material($0) }))
        }

        // Named prediction candidates — see the matching comment in buildProduce().
        let milkColor = UIColor.white
        let milk = ModelEntity(mesh:.generateBox(size:[0.07,0.22,0.07]), materials:[Market.material(milkColor)])
        milk.name = "HeroProduct_1_Milk"; milk.position = [-1.75,1.06,z]
        let label = ModelEntity(mesh:.generateBox(size:[0.072,0.10,0.001]), materials:[Market.material(UIColor(red:0.10,green:0.30,blue:0.75,alpha:1))])
        label.position = [0,0.02,0.036]; milk.addChild(label)
        products[milk.name] = milk; originalColors[milk.name] = milkColor
        world.addChild(milk)

        let cheeseColor = UIColor(red:0.95,green:0.85,blue:0.35,alpha:1)
        let cheese = ModelEntity(mesh:.generateBox(size:[0.09,0.05,0.09]), materials:[Market.material(cheeseColor)])
        cheese.name = "HeroProduct_1_Cheese"; cheese.position = [-1.75,0.63,z]
        products[cheese.name] = cheese; originalColors[cheese.name] = cheeseColor
        world.addChild(cheese)

        let yoghurtColor = UIColor(red:0.92,green:0.95,blue:0.75,alpha:1)
        let yoghurt = ModelEntity(mesh:.generateCylinder(height:0.09,radius:0.045), materials:[Market.material(yoghurtColor)])
        yoghurt.name = "HeroProduct_1_Yoghurt"; yoghurt.position = [-1.75,1.63,z]
        products[yoghurt.name] = yoghurt; originalColors[yoghurt.name] = yoghurtColor
        world.addChild(yoghurt)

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
        frame.box([0.04,2.2,0.55],at:[-0.72,1.1,0]); frame.box([0.04,2.2,0.55],at:[0.72,1.1,0])
        frame.box([1.44,2.2,0.02],at:[0,1.1,-0.265])
        let frameColor = UIColor(red:0.808,green:0.800,blue:0.792,alpha:1)
        shelf.addChild(try frame.entity("\(tag)Frame",materials:[Market.material(frameColor,roughness:0.5,texture:ProceduralTexture.brushedMetal(base:frameColor))]))
        for board in 0..<5 {
            let y = Float(0.25) + Float(board) * Float(0.4)
            shelf.addChild(Market.box("\(tag)Board\(board)",[1.44,0.025,0.52],[0,y,0],UIColor(white:0.972,alpha:1)))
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
                let label = color.blendedWithWhite()
                let labelText = packageName(tag: tag, type: type)
                let product = try mesh.entity(name,materials:[Market.material(color,roughness:0.4),Market.material(label,texture:ProceduralTexture.packageLabel(labelText, color:color))])
                let px = Float(-0.60) + Float(column)*Float(0.20)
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
        var counters = StoreMesh(), belts = StoreMesh()
        for index in 0..<4 {
            let x = Float(-2.4) + Float(index)*Float(1.8)
            counters.box([1.8,0.95,0.65],at:[x,0.475,z])
            belts.box([1.6,0.02,0.42],at:[x,0.96,z])
        }
        world.addChild(try counters.entity("CheckoutCounters",materials:[Market.material(UIColor(white:0.78,alpha:1))]))
        world.addChild(try belts.entity("ConveyorBelts",materials:[Market.material(UIColor(white:0.25,alpha:1))]))
        for index in 0..<4 {
            let x = Float(-2.4) + Float(index)*Float(1.8)
            var glass = Market.material(.white); glass.blending = .transparent(opacity:.init(floatLiteral:0.25))
            let divider = ModelEntity(mesh:.generateBox(size:[0.015,0.4,0.5]), materials:[glass])
            divider.position = [x+0.5,1.16,z]; world.addChild(divider)
            world.addChild(Market.box("PaymentTerminal_\(index)",[0.14,0.07,0.19],[x+0.65,1.02,z+0.15],.darkGray))
            let openSign = Entity(); openSign.position = [x,2.4,z]
            openSign.addChild(ModelEntity(mesh:.generateSphere(radius:0.06), materials:[Market.material(Market.green)]))
            let openText = Market.text("OPEN",width:0.18,height:0.05,size:0.032,color:.white,bold:true)
            openText.position = [-0.06,0.09,0.05]; openSign.addChild(openText)
            world.addChild(openSign)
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
        let e = ModelEntity(mesh:.generateBox(size:[0.22,0.16,0.16],cornerRadius:0.02),materials:[Market.material(UIColor(white:0.25,alpha:1))])
        e.name = "MiniBasket"
        return e
    }

    /// Populates `shoppers` in a fixed order — tick() switches on index to
    /// give each one its own behaviour. Indices: 0 beverages walker,
    /// 1 snacks browser, 2 walking-to-checkout, 3 at-checkout lean,
    /// 4 produce trolley-pusher, 5 staff restocking (no trolley/basket).
    private func buildNPCs() throws {
        let outfits: [UIColor] = [
            UIColor(red:0.12,green:0.18,blue:0.42,alpha:1),
            UIColor(red:0.52,green:0.52,blue:0.55,alpha:1),
            UIColor(red:0.72,green:0.15,blue:0.15,alpha:1),
            UIColor(red:0.82,green:0.72,blue:0.58,alpha:1),
            UIColor(red:0.18,green:0.18,blue:0.20,alpha:1),
            UIColor(red:0.22,green:0.52,blue:0.28,alpha:1)
        ]
        let skins: [UIColor] = [
            UIColor(red:0.87,green:0.72,blue:0.58,alpha:1),
            UIColor(red:0.55,green:0.38,blue:0.28,alpha:1),
            UIColor(red:0.92,green:0.80,blue:0.68,alpha:1)
        ]

        // Positions re-anchored to the Section 4 10-zone layout (beverages
        // z:-30.5, snacks z:-22.5, checkout z:-43, produce z:-6.5 unchanged).
        let beveragesWalker = makeNPC(position:[-1.2,0,-30.5],name:"Shopper_Beverages",outfit:outfits[0],skin:skins[0])
        let trolley0 = makeMiniTrolley(); trolley0.position = [0,0,0.32]; beveragesWalker.addChild(trolley0)
        world.addChild(beveragesWalker); shoppers.append(beveragesWalker)

        let snacksBrowser = makeNPC(position:[1.2,0,-22.5],name:"Shopper_Snacks",outfit:outfits[1],skin:skins[1])
        let basket1 = makeMiniBasket(); basket1.position = [0.22,0.75,0]; snacksBrowser.addChild(basket1)
        world.addChild(snacksBrowser); shoppers.append(snacksBrowser)

        let checkoutWalker = makeNPC(position:[-0.7,0,-38],name:"Shopper_Checkout",outfit:outfits[2],skin:skins[2])
        let trolley2 = makeMiniTrolley(); trolley2.position = [0,0,0.32]; checkoutWalker.addChild(trolley2)
        world.addChild(checkoutWalker); shoppers.append(checkoutWalker)

        let atCheckout = makeNPC(position:[-1.6,0,-43],name:"Shopper_AtCheckout",outfit:outfits[3],skin:skins[2])
        world.addChild(atCheckout); shoppers.append(atCheckout)

        let produceWalker = makeNPC(position:[-0.5,0,-6.5],name:"Shopper_Produce",outfit:outfits[4],skin:skins[0])
        let trolley4 = makeMiniTrolley(); trolley4.position = [0,0,0.32]; produceWalker.addChild(trolley4)
        world.addChild(produceWalker); shoppers.append(produceWalker)

        let staff = makeNPC(position:[1.5,0,-18.5],name:"Staff_Restocking",outfit:outfits[5],skin:skins[1])
        world.addChild(staff); shoppers.append(staff)
    }

    // MARK: - Trolley (unchanged mechanics, non-metallic frame per earlier fix)

    private func buildTrolley() throws {
        trolley.name = "StationaryTrolley"; trolley.position = [0,0,-0.9]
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
            }
        }
        basket.name = "TrolleyBasket"; basket.position = [0,0.70,0]; trolley.addChild(basket)
    }

    // MARK: - Item counter (Section 9: small spatial UI as light feedback)

    private func buildItemCounter() {
        itemCounter.name = "ItemCounter"
        itemCounter.position = [0.26,1.05,0.05]
        trolley.addChild(itemCounter)
    }

    /// Unobtrusive by design: stays hidden until there's actually something
    /// to report, rather than showing "0" the whole time.
    private func updateItemCounterDisplay() {
        itemCounter.children.removeAll()
        let count = basket.children.count
        guard count > 0 else { return }
        itemCounter.addChild(Market.box("ItemCounterBadge",[0.10,0.05,0.006],[0,0,0],Market.green))
        let text = Market.text("\(count)",width:0.08,height:0.035,size:0.030,color:.white,bold:true)
        text.position = [-0.028,0.010,0.006]
        itemCounter.addChild(text)
    }

    private func makeHand(left: Bool) -> Entity {
        let root = Entity(); root.name = left ? "LeftHand" : "RightHand"
        let skin = Market.material(Market.skin,roughness:0.8)
        let palm = ModelEntity(mesh:.generateBox(size:[0.08,0.02,0.10],cornerRadius:0.009),materials:[skin])
        root.addChild(palm)
        let forearm = ModelEntity(mesh:.generateBox(size:[0.054,0.24,0.054],cornerRadius:0.027),materials:[skin])
        forearm.position = [0,-0.025,0.14]; forearm.orientation = simd_quatf(angle:Float.pi/Float(2),axis:[1,0,0]); root.addChild(forearm)
        for index in 0..<4 {
            let pivot = Entity(); pivot.name = "Finger_\(index)"
            let x = Float(-0.028) + Float(index)*Float(0.018)
            pivot.position = [x,0,-0.045]
            let finger = ModelEntity(mesh:.generateCylinder(height:0.06,radius:0.0075),materials:[skin])
            finger.position = [0,0,-0.03]
            finger.orientation = simd_quatf(angle:Float.pi/Float(2),axis:[1,0,0]); pivot.addChild(finger)
            root.addChild(pivot); if !left { fingers.append(pivot) }
        }
        let thumb = ModelEntity(mesh:.generateCylinder(height:0.055,radius:0.009),materials:[skin])
        let sign: Float = left ? 1 : -1
        thumb.position = [sign*0.045,0,-0.015]
        thumb.orientation = simd_quatf(angle:sign*Float(0.8),axis:[0,0,1]); root.addChild(thumb)
        root.scale = SIMD3<Float>(repeating:0.6)
        root.orientation = simd_quatf(angle:Float(-0.3),axis:[1,0,0])
        return root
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

    // MARK: - Choice explanation panel

    /// Choice, reason and the participant's own data are shown together so the
    /// replica's inference stays open to reflection (paper, RQ1-RQ3).
    private func rebuildBubble(for scenarioStep: ScenarioStep, stepIndex: Int) {
        bubble.stopAllAnimations()
        bubble.scale = .one
        bubble.children.removeAll()
        let panel = Entity(); panel.name = "BubbleContent"
        bubble.addChild(panel)
        let itemsHeight: Float = scenarioStep.isCheckout ? 0.22 : 0.12
        let panelHeight: Float = 0.74 + itemsHeight
        let border = Market.box("BubbleBorder",[1.10,panelHeight,0.010],[0,0,-0.003],Market.green)
        border.model?.materials = [UnlitMaterial(color:Market.green)]
        panel.addChild(border)
        let body = Market.box("BubbleBody",[1.06,panelHeight - 0.04,0.012],[0,0,0.003],.white)
        var glass = UnlitMaterial(color:.white)
        glass.blending = .transparent(opacity:.init(floatLiteral:0.94)); body.model?.materials = [glass]
        panel.addChild(body)
        let tail = ModelEntity(mesh:.generateBox(size:[0.06,0.06,0.01]),materials:[UnlitMaterial(color:.white)])
        tail.position = [-0.42,-panelHeight / 2,-0.001]; tail.orientation = simd_quatf(angle:Float.pi/Float(4),axis:[0,0,1])
        panel.addChild(tail)
        let charcoal = UIColor(red:0.08,green:0.08,blue:0.10,alpha:1)
        let left: Float = -0.48
        var y = panelHeight / 2 - 0.05
        func add(_ entity: Entity, x: Float = left) { entity.position = [x,y,0.02]; panel.addChild(entity) }

        add(Market.text(scenarioStep.title,width:0.66,height:0.06,size:0.034,color:Market.green,bold:true))
        add(Market.text("STOP \(stepIndex+1) OF \(steps.count)",width:0.24,height:0.04,size:0.022,color:Market.green,bold:true),x:0.25)
        y -= 0.09
        add(Market.text(scenarioStep.isCheckout ? "YOUR REPLICA'S BASKET" : "YOUR REPLICA CHOSE",width:0.50,height:0.035,size:0.022,color:charcoal,bold:true))
        y -= 0.045
        add(Market.text(scenarioStep.displayItems,width:0.92,height:itemsHeight,size:0.023,color:charcoal))
        y -= itemsHeight + 0.02
        add(Market.text(scenarioStep.isCheckout ? "WHAT THIS BASKET SUGGESTS" : "WHY IT CHOSE THESE FOR YOU",width:0.60,height:0.035,size:0.022,color:charcoal,bold:true))
        y -= 0.045
        add(Market.text(scenarioStep.reasoning,width:0.92,height:0.17,size:0.024,color:charcoal))
        y -= 0.19
        add(Market.text("BASED ON YOUR DATA",width:0.50,height:0.035,size:0.022,color:Market.green,bold:true))
        y -= 0.045
        add(Market.text(scenarioStep.displayEvidence,width:0.92,height:0.10,size:0.022,color:charcoal,italic:true))
        y -= 0.12
        add(Market.text("Simulated prediction from your uploaded data — not a record of real purchases.",width:0.92,height:0.03,size:0.017,color:.darkGray,italic:true))
        panel.scale = .init(repeating:0.001)
        panel.move(to:Transform(scale:.one),relativeTo:bubble,duration:0.35,timingFunction:.easeOut)
    }

    private func dismissBubble() {
        guard let panel = bubble.findEntity(named:"BubbleContent") else { return }
        panel.stopAllAnimations()
        panel.move(to:Transform(scale:.init(repeating:0.001)),relativeTo:bubble,duration:0.25,timingFunction:.easeIn)
    }

    private func positionBubble(for scenarioStep: ScenarioStep) {
        guard let product = scenarioStep.choices.compactMap({ products[$0.entityName] }).first else {
            bubble.position = [0,1.78,-1.70]
            return
        }
        // Place the larger explanation panel opposite the selected shelf,
        // at eye level and clear of the fixed trolley controls.
        let productWorld = product.position(relativeTo:nil)
        bubble.position = [productWorld.x < 0 ? 0.58 : -0.58,1.78,-1.70]
    }

    // MARK: - Sequencing and lifecycle

    private func runCutscene() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-stop") {
            sceneZ = stepOffsets[0]; world.position = [0,0,sceneZ]
            state = .generating; generate(); return
        }
        #endif
        actionTask?.cancel()
        actionTask = Task { @MainActor in
            state = .cutscene
            sceneZ = -2; world.position = [0,0,sceneZ]
            pickupInProgress = false
            for door in doors { door.position.x = door.name == "DoorLeft" ? -0.48 : 0.48 }
            titleCard.children.removeAll()
            let backing = ModelEntity(mesh:.generateBox(size:[1.42,0.34,0.01],cornerRadius:0.02),materials:[UnlitMaterial(color:Market.green)])
            backing.position = [0,-0.05,0]; titleCard.addChild(backing)
            let title = Market.text("GROCERY SHOPPING · YOUR DIGITAL REPLICA",width:1.3,height:0.08,size:0.045,color:.white,bold:true)
            title.position = [-0.65,0.08,0.01]; titleCard.addChild(title)
            let intro = Market.text("Your replica will shop as you, using only your uploaded purchasing and economic data. It explains each choice. Press END at any time to stop.",width:1.3,height:0.12,size:0.026,color:.white)
            intro.position = [-0.65,-0.04,0.01]; titleCard.addChild(intro)
            titleCard.scale = .init(repeating:0.001)
            titleCard.move(to:Transform(scale:.one,translation:titleCard.position),relativeTo:titleCard.parent,duration:0.4,timingFunction:.easeOut)
            do {
                // Long enough to read the intro card before the doors open.
                try await Task.sleep(for:.milliseconds(4500))
                for door in doors {
                    let sign: Float = door.name == "DoorLeft" ? -1 : 1
                    door.move(to:Transform(translation:[sign*0.9,1.4,1.2]),relativeTo:world,duration:0.8,timingFunction:.easeInOut)
                }
                try await Task.sleep(for:.milliseconds(900))
                beginWalk(to:0)
                while isWalking { try await Task.sleep(for:.milliseconds(32)) }
                titleCard.move(to:Transform(scale:.init(repeating:0.001),translation:titleCard.position),relativeTo:titleCard.parent,duration:0.3,timingFunction:.easeIn)
                try Task.checkCancellation()
                state = .generating
                generate()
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
            advanceToStep(0)
        }
    }

    private func endControlTapped() {
        print("[Scenario] END tapped")
        close(completed:false)
    }

    private func nextControlTapped() {
        print("[Scenario] NEXT tapped — state: \(state), steps: \(steps.count), pickup: \(pickupInProgress)")
        guard case .atShelf(let current) = state, !pickupInProgress, !steps.isEmpty else {
            print("[Scenario] NEXT ignored while preparing or moving")
            return
        }
        if current == steps.count - 1 {
            print("[Scenario] FINISH tapped — completing Grocery Shopping")
            close(completed:true)
        } else {
            advanceToStep(current + 1)
        }
    }

    private func beginWalk(to targetOffset: Float) {
        dismissBubble()
        startZ = sceneZ; targetZ = targetOffset
        let distance = abs(targetZ-startZ)
        travelDuration = max(Float(0.8), distance / walkSpeed)
        transitionStart = Date.timeIntervalSinceReferenceDate; walkPhase = 0; isWalking = true
        lastFootstepTick = -1
        state = .walking
        print("[Scenario] Guided movement to stop \(step + 1)")
    }

    private func advanceToStep(_ next: Int) {
        guard steps.indices.contains(next), stepOffsets.indices.contains(next) else { return }
        actionTask?.cancel()
        step = next
        print("[Scenario] Step transition -> \(next)")
        actionTask = Task { @MainActor in
            do {
                restoreHighlights()
                beginWalk(to:stepOffsets[next])
                while isWalking { try await Task.sleep(for:.milliseconds(32)) }
                try Task.checkCancellation()
                state = .atShelf(next)
                pickupInProgress = true
                defer { pickupInProgress = false }
                setHighlight(step:next,on:true)
                bubble.stopAllAnimations()
                positionBubble(for:steps[next])
                rebuildBubble(for:steps[next], stepIndex:next)
                audio.speakReasoning(steps[next].reasoning)
                try await Task.sleep(for:.milliseconds(1000))
                try Task.checkCancellation()
                if !steps[next].isCheckout { try await reachAndPlace(step:next) }
                else {
                    // Checkout: nothing new to grab — the grand-reveal glow
                    // across every product already placed is the moment.
                    audio.playCheckoutBeep()
                    for tick in 0..<94 {
                        let progress = Float(tick)/Float(93)
                        setAllHighlightStrength(sin(progress*Float.pi))
                        try await Task.sleep(for:.milliseconds(32))
                    }
                    restoreHighlights()
                }
            } catch { }
        }
    }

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
        // Index order matches buildNPCs(): 0 beverages walker, 1 snacks
        // browser, 2 walking-to-checkout, 3 at-checkout lean, 4 produce
        // trolley-pusher, 5 staff restocking. Base positions here mirror
        // each NPC's spawn position in buildNPCs().
        let depthScale: Float = 1
        let baseX: [Float] = [-1.2, 1.2, -0.7, -1.6, -0.5, 1.5]
        // Section 6: light reactive AI. NPCs are children of `world`, which
        // scrolls to simulate walking, so an NPC's position in the fixed
        // (cart/viewer) frame is its local position offset by how far the
        // scene has moved — the same "offset ≈ -localZ" composition used
        // everywhere else in this file for placing zones relative to the
        // walk. The trolley is the cart's actual fixed position, not a
        // hardcoded guess.
        let cartZ = trolley.position.z
        let reactionRadius: Float = 2.5
        for (index,shopper) in shoppers.enumerated() {
            var xOffset: Float = 0
            switch index {
            case 0:
                let sway = sin(clockTime*Float(2)*Float.pi/Float(4))
                shopper.position.z = (-30.5 + sway*Float(2))*depthScale
                shopper.orientation = simd_quatf(angle:sway*Float(6)*Float.pi/Float(180),axis:[0,1,0])
            case 1:
                xOffset = sin(clockTime*Float(2)*Float.pi/Float(2.5))*Float(0.02)
            case 2:
                shopper.position.z = (-39 + sin(clockTime * 0.25) * 2)*depthScale
            case 3:
                shopper.position.y = sin(clockTime*Float(2)*Float.pi/Float(3))*Float(0.03)
            case 4:
                shopper.position.z = (-7.5 + sin(clockTime * 0.35) * 1.0)*depthScale
            case 5:
                let bend = max(Float(0),sin(clockTime*Float(2)*Float.pi/Float(2.2)))
                shopper.orientation = simd_quatf(angle:bend*Float(0.35),axis:[1,0,0])
            default: break
            }
            let worldZ = shopper.position.z + world.position.z
            let distance = simd_length(SIMD2<Float>(shopper.position.x+world.position.x-trolley.position.x,worldZ-cartZ))
            let proximity = max(Float(0), Float(1) - distance/reactionRadius)
            if [0,2,4].contains(index) {
                for (name, sign): (String, Float) in [("WalkingArmLeft",1),("WalkingArmRight",-1),("WalkingLegLeft",-1),("WalkingLegRight",1)] {
                    shopper.findEntity(named:name)?.orientation = simd_quatf(angle:sin(clockTime*3.5)*0.18*sign*(1-proximity),axis:[1,0,0])
                }
            }
            if index == 5 {
                // Staff pauses restocking rather than sidestepping.
                if proximity > Float(0.3) { shopper.orientation = simd_quatf(angle:0,axis:[1,0,0]) }
            } else {
                let sidestep = proximity * Float(0.35) * (baseX[index] < 0 ? Float(-1) : Float(1))
                shopper.position.x = baseX[index] + xOffset + sidestep
            }
        }
        // Golden outlines breathe between ~1.06x and ~1.10x over ~0.9s.
        for name in outlineNames {
            guard let outline = world.findEntity(named:name) else { continue }
            outline.scale = SIMD3<Float>(repeating: Float(1.08)+Float(0.02)*sin(clockTime*Float(2)*Float.pi/Float(0.9)))
        }
        audio.updateFridgeDistance(sceneZ:sceneZ)
        let moving = isWalking
        audio.setTrolleySqueaking(moving)
        let vignetteTarget: Float = moving ? 0.35 : 0
        vignetteOpacity += (vignetteTarget-vignetteOpacity) * Float(0.08)
        updateVignetteOpacity(vignetteOpacity)
        guard isWalking else { return }
        let elapsed = Float(Date.timeIntervalSinceReferenceDate-transitionStart)
        walkPhase = elapsed
        let t = min(Float(1),elapsed/max(travelDuration,Float(0.01)))
        let eased = t*t*(Float(3)-Float(2)*t)
        sceneZ = startZ+(targetZ-startZ)*eased
        let envelope = sin(t*Float.pi)
        // Keep the automatic entrance bob small; manual travel has no artificial head bob.
        let bob = sin(walkPhase*Float(2)*Float.pi*Float(1.8))*Float(0.012)*envelope
        let sway = sin(walkPhase*Float(2)*Float.pi*Float(0.9))*Float(0.012)*envelope
        // Widened from 0.28s after on-device feedback that the audio was
        // "so annoying" — at the old interval a single ~6-9s walk fired
        // 20-30 footstep clicks; this roughly halves that.
        if walkPhase-lastFootstepTick >= Float(0.5) {
            lastFootstepTick = walkPhase
            audio.playFootstep()
        }
        world.position = SIMD3<Float>(-sway,-bob,sceneZ)
        leftHand.position = leftRest+SIMD3<Float>(sway,bob*Float(0.4),0)
        rightHand.position = rightRest+SIMD3<Float>(-sway,-bob*Float(0.4),0)
        // Section 9: the cart itself never moved before — hands bobbed while
        // it sat perfectly still, which read as disconnected from "pushing"
        // it. Gentler amplitude than the hands (a loaded trolley doesn't
        // bounce as freely), plus a small roll for a wheels-on-tile feel.
        trolley.position = SIMD3<Float>(sway*Float(0.3),bob*Float(0.25),-0.9)
        trolley.orientation = simd_quatf(angle:sway*Float(0.4),axis:[0,0,1])
        if t >= 1 {
            isWalking = false; world.position = [0,0,targetZ]
            leftHand.position = leftRest; rightHand.position = rightRest
            trolley.position = [0,0,-0.9]; trolley.orientation = simd_quatf(angle:0,axis:[0,0,1])
        }
    }

    private func reachAndPlace(step: Int) async throws {
        rightHand.move(to:Transform(scale:rightHand.scale,rotation:rightHand.orientation,translation:reachPosition),relativeTo:nil,duration:0.8,timingFunction:.easeInOut)
        for finger in fingers {
            let rotation = simd_quatf(angle:Float(-0.6),axis:[1,0,0])
            finger.move(to:Transform(rotation:rotation,translation:finger.position),relativeTo:rightHand,duration:0.5,timingFunction:.easeInOut)
        }
        try await Task.sleep(for:.milliseconds(800))
        let rotation = simd_quatf(angle:Float(-0.9),axis:[1,0,0])
        for finger in fingers {
            finger.move(to:Transform(rotation:rotation,translation:finger.position),relativeTo:rightHand,duration:0.3,timingFunction:.easeInOut)
        }
        try await Task.sleep(for:.milliseconds(300))
        guard steps.indices.contains(step) else { return }
        let selected = steps[step].choices.compactMap { choice -> (GroceryChoice, ModelEntity)? in
            guard let product = products[choice.entityName] else { return nil }
            return (choice, product)
        }
        guard !selected.isEmpty else { return }
        audio.playGrab()
        rightHand.move(to:Transform(scale:rightHand.scale,rotation:rightHand.orientation,translation:rightRest),relativeTo:nil,duration:0.6,timingFunction:.easeInOut)
        var productsForBasket: [Entity] = []
        for (index, pair) in selected.enumerated() {
            let (choice, source) = pair
            collectedNames.insert(choice.entityName)
            let grabbed = source.clone(recursive:true)
            source.move(to:Transform(scale:.init(repeating:0.001),rotation:source.orientation,translation:source.position),relativeTo:source.parent,duration:0.2,timingFunction:.easeIn)
            grabbed.name = "BasketProduct_\(step)_\(index)"
            if let model = grabbed.components[ModelComponent.self] { basketMaterials[grabbed.name] = model.materials }
            world.addChild(grabbed)
            grabbed.setPosition(source.position(relativeTo:world),relativeTo:world)
            let slot = basket.children.count + index
            let x = Float(slot % 3 - 1)*Float(0.12)
            let z = Float(slot / 3)*Float(0.1)-Float(0.05)
            let target = basket.convert(position:[x,0,z],to:world)
            grabbed.move(to:Transform(scale:SIMD3<Float>(repeating:0.65),translation:target),relativeTo:world,duration:0.55+Double(index)*0.10,timingFunction:.easeInOut)
            productsForBasket.append(grabbed)
        }
        // Keep each clone in world space until its visible move has finished.
        // Parenting it sooner cancels the animation before it reaches the basket.
        try await Task.sleep(for:.milliseconds(900))
        try Task.checkCancellation()
        for grabbed in productsForBasket {
            grabbed.setParent(basket,preservingWorldTransform:true)
        }
        audio.playPlace()
        updateItemCounterDisplay()
        for finger in fingers {
            finger.move(to:Transform(translation:finger.position),relativeTo:rightHand,duration:0.25,timingFunction:.easeInOut)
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

    private func addOutline(to product: ModelEntity, name: String) {
        removeOutline(named: name)
        // .clone() returns the base Entity type (not ModelEntity), so the
        // material update goes through the ModelComponent directly rather
        // than the ModelEntity-only `.model` convenience property.
        let outline = product.clone(recursive:false)
        outline.name = name
        outline.scale = SIMD3<Float>(repeating:1.08)
        var gold = Market.material(Market.gold, glow:0.4)
        gold.blending = .transparent(opacity:.init(floatLiteral:0.16))
        if var model = outline.components[ModelComponent.self] {
            model.materials = Array(repeating: gold, count: model.materials.count)
            outline.components[ModelComponent.self] = model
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
        for entity in basket.children {
            guard let original = basketMaterials[entity.name], var model = entity.components[ModelComponent.self] else { continue }
            model.materials = original.map { material in
                guard var pbr = material as? PhysicallyBasedMaterial else { return material }
                pbr.emissiveColor = .init(color:Market.gold)
                pbr.emissiveIntensity = strength * 0.35
                return pbr
            }
            entity.components.set(model)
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
        isWalking = false; world.stopAllAnimations(recursive:true)
        rightHand.stopAllAnimations(recursive:true); trolley.stopAllAnimations(recursive:true)
        audio.stopAll()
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
            GroceryChoice(label:"Water", exampleBrand:"Spring Select", attribute:"value pack", priceLevel:"$ low", entityName:"Product_Beverages_0_0"),
            GroceryChoice(label:"Juice", exampleBrand:"Orchard Select", attribute:"organic", priceLevel:"$$ mid", entityName:"Product_Beverages_0_1"),
            GroceryChoice(label:"Cola", exampleBrand:"Classic Cola", attribute:"classic", priceLevel:"$ low", entityName:"Product_Beverages_0_2"),
            GroceryChoice(label:"Tea", exampleBrand:"Daily Brew", attribute:"fair-trade", priceLevel:"$$ mid", entityName:"Product_Beverages_0_3")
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
        Make a simulated grocery prediction from the supplied profile evidence. For each stop, select exactly two distinct options from the supplied candidate list that best fit the participant's Purchasing Behaviour and Economic Categories, matching each option's trait and price level against stated shopping preferences, habits and economic categories. Use only that evidence. The result is a likely simulated selection, never a verified purchase or a claim of fact.
        Explain the selection in one or two short, plain-English sentences addressed to the participant as "you", naming the profile signal behind it. Quote the profile phrases you relied on exactly as written. Do not invent purchases, brands, prices, financial facts, demographics, health information, confidence scores or statistics. At checkout, summarise the selected basket and describe only an evidence-supported shopping pattern; state the limitation when evidence is insufficient.
        """

        var result: [ScenarioStep] = []
        for template in templates {
            guard !Task.isCancelled else { return [] }
            if template.isCheckout {
                let summary = basketSummary(from: result)
                var reasoning = "This basket summarises simulated selections. The algorithm can use only the available purchasing and economic profile sections, so it cannot verify purchases or infer personal finances."
                if !evidence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   case .available = SystemLanguageModel.default.availability {
                    do {
                        let session = LanguageModelSession(instructions: instructions)
                        let response = try await session.respond(
                            to: "Checkout basket: \(summary). Profile evidence:\n\(evidence)",
                            generating: ScenarioNarration.self
                        )
                        let generated = response.content.reasoning.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !generated.isEmpty { reasoning = generated }
                    } catch {
                        print("[Scenario] Checkout reasoning fallback: \(error)")
                    }
                }
                // The checkout recaps every profile signal the trip relied on.
                var combined: [String] = []
                for phrase in result.flatMap(\.evidence) where !combined.contains(phrase) { combined.append(phrase) }
                result.append(ScenarioStep(title:template.title,choices:[],reasoning:reasoning,evidence:Array(combined.prefix(3)),isCheckout:true,checkoutSummary:summary))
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
                    let session = LanguageModelSession(instructions: instructions)
                    let response = try await session.respond(
                        to: "Stop: \(template.title). Candidate options: \(suppliedCandidates). Return exactly two distinct zero-based candidate indexes and explain why those two options fit the profile evidence. Profile evidence:\n\(evidence)",
                        generating: GroceryPrediction.self
                    )
                    if let selected = validatedChoices(response.content.selectedOptionIndexes, from: template.candidates) {
                        choices = selected
                        let generated = response.content.reasoning.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !generated.isEmpty { reasoning = generated }
                        cited = validatedEvidence(response.content.evidencePhrases, in: evidence)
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
    static func validatedEvidence(_ phrases: [String], in evidence: String) -> [String] {
        let haystack = evidence.lowercased()
        var kept: [String] = []
        for phrase in phrases {
            let trimmed = phrase.trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”‘’•-*. ").union(.whitespacesAndNewlines))
            guard trimmed.count >= 3, trimmed.count <= 80,
                  haystack.contains(trimmed.lowercased()),
                  !kept.contains(where: { $0.lowercased() == trimmed.lowercased() }) else { continue }
            kept.append(trimmed)
        }
        return Array(kept.prefix(2))
    }

    private static func basketSummary(from steps: [ScenarioStep]) -> String {
        steps.filter { !$0.isCheckout }.map { step in
            "\(step.title): \(step.choices.map { $0.label.lowercased() }.joined(separator: ", "))"
        }.joined(separator: "\n")
    }
}

@Generable
struct ScenarioNarration {
    var reasoning: String
}

/// Structured output keeps the model's choices tied to visible shelf entities.
@Generable
struct GroceryPrediction {
    @Guide(description: "Exactly two distinct zero-based indexes from the candidate options.", .count(2), .element(.range(0...3)))
    var selectedOptionIndexes: [Int]

    @Guide(description: "One or two short, plain-English sentences, addressed to the participant as 'you', explaining why these simulated selections fit the supplied profile evidence.")
    var reasoning: String

    @Guide(description: "One or two short phrases copied word-for-word from the profile evidence that the selection relies on.", .maximumCount(2))
    var evidencePhrases: [String]
}
