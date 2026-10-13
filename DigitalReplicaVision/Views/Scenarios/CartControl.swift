//
//  CartControl.swift
//  DigitalReplicaVision
//
//  The participant moves through the store by holding the cart handle with
//  their real hands and pushing forward. They only control go/stop; the route
//  and its turns come from StorePath. When hand tracking can't be used (the
//  simulator, no permission, or forced by the researcher) the cart moves by
//  itself after NEXT ("auto" mode).
//

import Foundation
import ARKit
import QuartzCore

enum CartControlMode: String, Sendable {
    /// The participant pushes the cart with their hands.
    case hands
    /// The cart follows the replica by itself after NEXT.
    case auto
}

/// One tracked hand, in immersive-space coordinates (metres).
struct HandSample: Sendable {
    var wrist: SIMD3<Float>
    var palm: SIMD3<Float>
    var thumbTip: SIMD3<Float>
    var indexTip: SIMD3<Float>
    var middleTip: SIMD3<Float>

    /// Thumb and index fingertips touching.
    var pinchDistance: Float { simd_distance(thumbTip, indexTip) }
    /// Middle fingertip curled in towards the palm.
    var curlDistance: Float { simd_distance(middleTip, palm) }
}

/// Turns hand positions into "is the handle held" and a forward speed.
/// A hand grips when its palm is close to the handle bar and it is pinched or
/// curled. Pushing the gripping hand(s) forward past a small dead-zone moves
/// the cart; letting go or pulling back slows to a stop.
struct CartPushController {
    enum Contact: Equatable { case none, near, gripping }

    private(set) var contact: Contact = .none
    /// Smoothed forward speed (m/s) to feed into the trip motion.
    private(set) var speed: Float = 0
    /// Smoothed forward push of the gripping hands since they gripped (metres).
    private(set) var push: Float = 0
    /// Hands-on time ends any grip; used after a button press so a pinch on a
    /// button never starts pushing the cart.
    var suppressedUntil: TimeInterval = 0

    private var references: [Int: SIMD3<Float>] = [:]

    /// - Parameters:
    ///   - hands: index 0 = left, 1 = right; nil when that hand isn't tracked.
    ///   - handle: the handle bar's two ends, in the same coordinates as the hands.
    ///   - forward: the cart's forward direction (unit vector, horizontal).
    ///   - movementAllowed: false at stops, so pushing does nothing there.
    mutating func update(hands: [HandSample?], handle: (SIMD3<Float>, SIMD3<Float>), forward: SIMD3<Float>,
                         movementAllowed: Bool, dt: Float, now: TimeInterval) {
        var anyNear = false
        var displacements: [Float] = []
        let suppressed = now < suppressedUntil
        for (index, hand) in hands.enumerated() {
            guard let hand, !suppressed else { references[index] = nil; continue }
            let distance = Self.distance(from: hand.palm, toSegment: handle)
            let closed = hand.pinchDistance < SeatedLayout.gripPinchDistance || hand.curlDistance < SeatedLayout.gripCurlDistance
            let stillClosed = hand.pinchDistance < SeatedLayout.releasePinchDistance || hand.curlDistance < SeatedLayout.releaseCurlDistance
            if let reference = references[index] {
                // Keep holding while the hand stays closed and roughly on the handle.
                if stillClosed && distance < SeatedLayout.gripReleaseRadius {
                    displacements.append(max(0, simd_dot(hand.palm - reference, forward)))
                } else {
                    references[index] = nil
                }
            } else if closed && distance < SeatedLayout.gripRadius {
                references[index] = hand.palm
                displacements.append(0)
            }
            if distance < SeatedLayout.gripNearRadius { anyNear = true }
        }
        contact = references.isEmpty ? (anyNear && !suppressed ? .near : .none) : .gripping
        // Light low-pass so small shakes don't move the cart.
        let raw = displacements.isEmpty ? 0 : displacements.reduce(0, +) / Float(displacements.count)
        push += (raw - push) * min(1, dt * SeatedLayout.pushSmoothing)
        let effort = min(1, max(0, (push - SeatedLayout.pushDeadZone) / (SeatedLayout.pushFullSpeed - SeatedLayout.pushDeadZone)))
        let target = (contact == .gripping && movementAllowed) ? effort * SeatedLayout.maxPushSpeed : 0
        let step = SeatedLayout.pushAcceleration * dt
        speed = target > speed ? min(target, speed + step) : max(target, speed - step)
    }

    /// Forget any grip (e.g. after a button press).
    mutating func release(until time: TimeInterval) {
        suppressedUntil = time
        references.removeAll()
        contact = .none
    }

    static func distance(from point: SIMD3<Float>, toSegment segment: (SIMD3<Float>, SIMD3<Float>)) -> Float {
        let (a, b) = segment
        let ab = b - a
        let t = min(1, max(0, simd_dot(point - a, ab) / max(simd_length_squared(ab), 0.000_001)))
        return simd_distance(point, a + ab * t)
    }
}

/// Reads the participant's hands with ARKit while the immersive space is open.
@MainActor
final class HandTrackingInput {
    private let session = ARKitSession()
    private let provider = HandTrackingProvider()
    private(set) var isRunning = false

    /// Starts hand tracking, or explains why it can't run.
    func start() async -> (running: Bool, reason: String) {
        #if targetEnvironment(simulator)
        return (false, "running in the simulator")
        #else
        guard HandTrackingProvider.isSupported else { return (false, "hand tracking is not supported on this device") }
        let authorization = await session.requestAuthorization(for: [.handTracking])
        guard authorization[.handTracking] == .allowed else { return (false, "hand tracking permission was not given") }
        do {
            try await session.run([provider])
            isRunning = true
            return (true, "hand tracking running")
        } catch {
            return (false, "hand tracking could not start (\(error.localizedDescription))")
        }
        #endif
    }

    /// Latest left and right hand, in immersive-space coordinates.
    func latestHands() -> [HandSample?] {
        guard isRunning else { return [nil, nil] }
        let anchors = provider.latestAnchors
        return [anchors.leftHand, anchors.rightHand].map { anchor in
            guard let anchor, anchor.isTracked, let skeleton = anchor.handSkeleton else { return nil }
            func point(_ joint: HandSkeleton.JointName) -> SIMD3<Float> {
                let transform = anchor.originFromAnchorTransform * skeleton.joint(joint).anchorFromJointTransform
                return SIMD3<Float>(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
            }
            let wrist = point(.wrist)
            return HandSample(wrist: wrist,
                              palm: (wrist + point(.middleFingerKnuckle)) / 2,
                              thumbTip: point(.thumbTip),
                              indexTip: point(.indexFingerTip),
                              middleTip: point(.middleFingerTip))
        }
    }

    func stop() {
        session.stop()
        isRunning = false
    }
}
