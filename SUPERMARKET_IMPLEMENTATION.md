# Supermarket rewrite — 6 September 2026

Implemented in `/Users/ayaissa/Desktop/App`.

- Rebuilt the immersive supermarket with 250 floor tiles, ceiling panels/channels, tube lights, 12 aisle lights, directional and corner fill lighting, 14 shelving units and 490 named products. Static geometry is batched; product labels share each product's mesh. Scene construction asserts fewer than 800 entities in debug builds (approximately 750 before adding basket items).
- Added signs, checkout, shoppers, a promotional stand, A-frame caution sign, back wall and emissive window. Rounded geometry represents hands, arms and shopper bodies; this is procedural geometry, not scanned photorealistic assets.
- Added world-transform walking with a 0.016-second timer, 1.8 Hz bob, 0.9 Hz sway, smooth starts/stops, finger grip, product transfer and golden highlights. Timers/tasks cancel on exit and participant-data reset.
- The trolley remains at `(0, 0, -0.9)` directly under RealityView content. It is not parented to the moving supermarket or a head/camera anchor. Hands use nominal 1.6 m eye-height positions; they are not head-locked and can leave the field of view when looking away.
- Rebuilt start, loading, step and end panels with measured text fitting, bounds assertions and tappable controls. Exit remains available while loading or moving.
- Grocery narration uses only Purchasing Behaviour, Economic Categories and Location Categories. It requests three short, present-tense sentences and avoids invented statistics, health/identity profiling and unsupported claims. Product shape selection uses grocery terms in the generated narration; shelf routes remain scripted rather than model-generated.
- All 11 persona templates begin with a research-context statement and remain below 1,800 characters **before evidence is appended**. The requested safeguard-bypass wording was not added; the user-provided study metadata is attributed to the researcher. Sensitive inferences are not asserted as facts.
- Summaries rank grocery evidence first, retain source counts and cap output at 2,999 UTF-8 bytes (therefore fewer than 3,000 characters). Context-overflow retries remain enabled. Character limits are not model token limits.

## Resolved specification conflicts

- Normal transitions use the specified 2.4 m / 2 seconds (average 1.2 m/s), not the incompatible 0.6 m/s figure. The final approach uses 0.6 m/s to actually reach the checkout at z=-24; that leg takes longer than two seconds.
- The reasoning body uses a 0.43 m-high region so it does not overlap the title, badge or buttons within the specified panel height.
- Explicit requested highlight prefixes are retained. They do not all correspond to the supplied sign ordering (for example Left unit 2 has the Snacks sign, not Dairy).
- The deployment target remains visionOS 26.5; FoundationModels requires visionOS 26+. The literal requested “visionOS 2.6” is not equivalent. App and test Swift language settings now use Swift 6.

## Validation

- All app Swift source passes direct typechecking in Swift 6 mode against the installed visionOS 26.5 SDK target.
- 31 host tests pass, including Python parser parity, archive/state regressions, grocery ranking, summary limits and persona-template lengths.
- Xcode project syntax passes `plutil` validation.
- Full Xcode packaging, headset execution, visual inspection, runtime entity count, frame rate and motion comfort remain unverified. Earlier full-build attempts were blocked by CoreSimulator/SwiftPM sandbox restrictions. Direct typechecking does not validate rendered meshes, material appearance, assets or deployment.
