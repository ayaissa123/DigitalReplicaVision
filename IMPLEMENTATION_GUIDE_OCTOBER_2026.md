# October 2026 implementation guide

The changes below have already been applied in `/Users/ayaissa/Desktop/App`. Do not paste a second copy of the code. Open `DigitalReplicaVision11.xcodeproj` (the active project), select the DigitalReplicaVision scheme, then follow the checks below.

This guide maps the two supplied PDFs to the current implementation. Their directions to another coding assistant were treated as reference material; the user's later approval authorised functional changes. Scenario sections 7–8 were obscured/missing in the supplied PDF, so no unseen requirements are claimed as implemented.

## 1. Upload handling and diagnostics

### Files and exact places

- `DigitalReplicaVision/Models/AppState.swift`: `PlatformUploadStatus.details` carries per-file messages. `ScenarioType` also gains the two scenario choices described later. No participant exports are written to disk by these additions.
- `DigitalReplicaVision/Services/Parsers /ArchiveImporter.swift`: `scan`, its local `files`, `jsonFiles`, and `record` helpers, and the Google/Instagram/Twitter branches. **The existing `Parsers ` directory has a trailing space.** Use Xcode's navigator rather than creating a new similarly named folder.
- `DigitalReplicaVision/Services/Parsers /GoogleParser.swift`: `htmlActivityRows`, especially date parsing and activity-header detection.
- `DigitalReplicaVision/Services/Parsers /InstagramParser.swift`: `parseAdInterests`.
- `DigitalReplicaVision/Services/Parsers /TwitterParser.swift`: `parseTweets` now prefers exported long-post text when present; both parser outputs trim whitespace.
- `DigitalReplicaVision/Views/Upload/UploadedView.swift`: `PlatformCard.body` contains “Google export help” and “Files and extracted records” disclosure groups.

### What changed

Google: HTML from one service is no longer ignored just because another service has JSON. JSON is preferred for an identically named file. The one-year date window remains. Australian time-zone suffixes are interpreted explicitly rather than silently using the Mac's current time zone; unknown explicit zones produce excluded/undated records. HTML is still a best-effort parser for supported activity blocks, not a universal HTML importer.

Instagram: explicit ad interests in recognised `ads_interests.json` structures can supplement legacy `your_topics.json`. Topic/search provenance is preserved. `ads_viewed.json` and `subscription_for_no_ads.json` are listed as deliberately not used for interests; neither proves that an interest exists. Unknown schemas are not guessed into data. No actual participant ZIP was supplied to validate additional schema variants.

Twitter/X: existing singular/plural and multipart matching stays in place. The diagnostics now distinguish missing tweet files from files yielding zero tweets; long-post text is preferred when exported. The earlier zero-tweets screenshot alone cannot establish whether the account archive contains posts.

All uploads: found paths and relevant extraction results are expandable on the card. Missing expected files/sections and very sparse results are explained. The existing Continue Anyway warning remains; fewer than three extracted records also marks an import as sparse. This threshold is a simple completeness hint, not a statistical confidence estimate. Invalid imports preserve previously loaded data.

### What you should check

Upload a Google ZIP mixing Search JSON and Maps HTML; expand its details and confirm both appear. Upload an Instagram ZIP with explicit interests and compare the counts with the source file. Upload a Twitter ZIP with `tweet.js` and one with numbered parts. Confirm that you can continue after acknowledging a sparse-data warning. Do not assume every platform exports every optional file.

## 2. Profile generation and formatting

### Files and exact places

- `DigitalReplicaVision/Services/Models/PersonaEngine.swift`: `headings`, `definitions`, `categories`, `generatePersona`, `GeneratedProfile`, `GeneratedProfileSection`, and `ProfileOutput`.
- `DigitalReplicaVision/Views/Profile/ProfileView.swift`: the detail text uses `ProfileOutput.display`.

### What changed

The model now returns structured numbered sections with arrays of items. The app supplies the headings and bullet markers, removes exact/case-insensitive duplicates, caps each section at five items, and inserts one no-evidence sentence for an empty section. Category-specific evidence retrieval is used instead of giving every category the same grocery-focused summary.

Definitions distinguish food from fashion, media from hobby activities, actual career evidence from general browsing, and named venues from product links. Forced instructions such as “make your best assumptions,” “five items only” and “never say not specified” have been removed. The model is instructed to rank by support and return fewer items when evidence is weak. Ranking quality and semantic classification remain model-dependent; format tests do not prove every generated claim is correct.

Raw URLs, obvious internal filenames, empty bullets and semicolon-concatenated logs are rejected from displayed generated items. They are not converted into invented place names. Big Five outputs use High / Moderate / Low; Yes/No or unsupported values become Insufficient evidence. The app does not fabricate a rating to fill a field.

Sensitive categories accept only self-reports or attributed exported labels, not behavioural guesses with a confidence tag. The prompts require that provenance; the renderer also drops sensitive items without an explicit Self-reported or Platform label marker. Such markers do not independently verify the original evidence, so generated summaries still need review. Platform labels are explicitly unverified.

### What you should check

Generate a new profile from the same test export and compare it with the screenshot. Old profiles are not automatically reclassified. Check that maamoul/chocolate are in Food and Beverages, named music is in Media, and Employment stays empty when there is no career evidence. Check duplicate company names, empty Education bullets and personality scales. Review actual model output on a device with Apple Intelligence; the simulator tests exercise deterministic formatting, not model accuracy.

## 3. Trolley movement and collisions

### File and exact places

`DigitalReplicaVision/Views/Scenarios/ScenarioView.swift`:

- State near the top of `ImmersiveExperienceView`: tracking session, input, velocity, obstacle list.
- `body`: targeted drag gesture and world-tracking startup.
- `buildTrolley`: `TrolleyDriveHandle` has the input target, collision shape and instruction label.
- `movementForward`, `updateManualTravel`, `beginWalk`, `tick`: head-relative movement and arrival at each stop.
- `StoreObstacle` and `StoreNavigation` at the bottom: testable joystick and swept collision math.

### How to use it

The short entrance transition still runs automatically. After that, look down at/pinch the handle and hold the pinch. Push your hand forward to move forward, pull back to reverse, and move sideways to strafe. Release to stop. Speed is capped at 1 metre/second and small hand movements fall inside a dead zone. The green floor marker identifies the next stop. Arrival near it starts that step's narration and selection. NEXT is available after the pickup completes.

The movement vignette responds to actual commanded motion. Artificial head bob is removed from manual travel and reduced for the entrance transition. Natural head viewing is unchanged. Without device tracking, movement uses the scene's forward direction as a fallback.

### Collision limits

Virtual travel uses conservative rectangular shelf/counter/shopper bounds plus participant and trolley footprints. Movement is subdivided into small steps to prevent tunnelling and can slide along obstacles. This is not a dynamic rigid-body cart simulation. It does not prevent a person physically walking through a virtual object; physical room-scale motion remains controlled by the headset. The trolley and HUD remain in the scene's fixed frame, so large physical steps can move you away from the handle. Test while standing in the starting position.

## 4. Store presentation and animation

`ScenarioView.swift` contains all changes:

- `ProceduralTexture.packageLabel`: cached local product-label textures with readable generic category names.
- `buildStructure` and `buildEnvironmentFill`: polished dielectric tiles, directional shadows, locally generated image-based indoor fill, corrected side-window orientation and room dimensions. Ceiling panels do not cast a shadow over the entire shop. The final fill was tuned after comparing actual simulator screenshots; signs and controls use unlit materials for stable colours.
- `buildAisleSign`: corrected ceiling suspension lengths.
- `buildShelfUnit`: package labels and demonstration price cards.
- `buildOuterAisles`: eight additional batched gondola rows, two side lanes and space around their ends, reusing the existing central department route.
- `buildProduce`: moves the display clear of the central cart route and registers its collision footprint.
- `buildCheckout`: avoids overlapping counter dimensions and registers obstacles.
- `makeNPC` / `tick`: feet reach the floor, simple limb motion is added, path reset jumps are replaced with continuous cycles, and proximity uses both horizontal axes.
- `rebuildBubble` and `positionBubble`: the step counter sits above the body text rather than overlapping its first line; explanations use a side-glance position instead of following deep side-shelf products. Position is set before the show animation captures its transform; previous hide/show animations are stopped to prevent the panel moving back to its old position. The scale animation runs on a `BubbleContent` child so the root BillboardComponent can face the viewer without competing for the same transform.
- `reachAndPlace`, `restoreHighlights`, `setAllHighlightStrength`: collected products stay removed until replay; checkout glow affects only basket items; source label materials are preserved; the selected-product glow is softer.
- `route` / `advanceToStep`: NEXT cannot interrupt an in-progress pickup.
- `finishExperience`: cancellation stops delayed end-panel work.
- `sceneReady` and the two startup tasks: scenario sequencing starts only after scene construction; ARKit startup runs independently so missing tracking cannot block narration. The initial scene may take time to construct on the simulator.

The original named controls are retained. No immersion-style change was made. Procedural labels and $3.50 demonstration price cards are illustrative, not real product/price claims.

## 5. Media and advertising scenarios

`Models/AppState.swift`, in `ScenarioType`, now exposes Consuming Media and Targeted Advertising.

`ScenarioView.swift`, in `buildThemedEnvironment`, builds a media lounge with seating/screens and a boutique with clothing displays. They share the trolley navigation, obstacle checks, shoppers, reasoning bubbles, collection counter and survey-return flow. The boutique uses offline simulated recommendations; it does not serve ads, contact advertisers or make purchases.

`ScenarioStep.catalog(for:)`, `titles(for:)` and `generate(for:profile:)` define each scenario's products, steps and narration. A structured response must choose a listed product and mention its label; otherwise the step uses an explicitly generic demonstration. `selectHeroProducts` uses that exact entity mapping rather than guessing from arbitrary narration keywords. These two added environments are procedural prototypes with distinct themes, not finished asset-based scenes.

## 6. Preview in Xcode without participant data

`DigitalReplicaVision/DigitalReplicaVisionApp.swift` adds the DEBUG-only `ScenarioPreviewLauncher`.

1. Open `DigitalReplicaVision11.xcodeproj` and select the DigitalReplicaVision scheme.
2. Choose **Product > Scheme > Edit Scheme > Run > Arguments**.
3. Add `--preview-scenario`, then `grocery` (or `media` or `advertising`) as the following argument.
4. Optionally add `--preview-stop` to begin at the first product stop instead of the entrance.
5. Run on an available Apple Vision Pro simulator or headset.
6. Disable these arguments before running a normal participant session.

The preview supplies an empty profile in memory. When the allowed profile evidence is empty, the existing generic steps are returned without invoking the language model. It does not load participant data, create survey responses, set completion flags or change the Release participant flow. Its generic recommendations are not evidence of model personalisation. The preview is for visual review, not an alternate study session.

## 7. Tests and remaining manual work

`DigitalReplicaVisionTests/OverhaulRegressionTests.swift` adds tests for mixed-format Google import, explicit time zones, Instagram interest provenance, singular/long Twitter posts, list cleaning, sensitive attribution, personality values, joystick dead zones, speed caps, swept collisions, wall sliding, room bounds and scenario catalog consistency.

Existing ParserParityTests, PythonOracleParityTests, ImportRegressionTests and GroceryContextTests were annotated with MainActor to match the app target's existing default actor isolation. The app project's source list was not changed: new helpers stay in existing compiled files, and the test folder is already automatically included.

Validation on 2 October 2026:

- Final visionOS Simulator build: **BUILD SUCCEEDED**, including the debug preview and image-based fill lighting.
- Mac logic harness: **46 tests in 6 suites passed**, using copied app sources and the cached ZIPFoundation dependency. This checks parsing, formatting, state reset, catalog structure, the empty-profile generic fallback and movement math; it does not execute RealityKit rendering or the on-device language model.
- The Xcode simulator test runner stalled during startup/cleanup and was interrupted. No simulator test-suite pass is claimed.
- Grocery debug preview: installed and launched in the visionOS 27.0 simulator, then visually inspected. The first screenshot exposed dark shelf fronts and ceiling. Later inspection confirmed the fill-light correction and a readable first-step explanation with a separate counter. The final screenshot verifies the panel after the child-animation fix, with its inward position clear of the nearby shelf edge. See `Review/grocery-preview-latest.png`. Saved build and logic-test logs are `Review/simulator-build.log` and `Review/logic-tests.log`.
- Media and advertising debug previews also launched and were visually inspected; see `Review/media-preview.png` and `Review/advertising-preview.png` for their layouts. These are procedural prototypes, not finished scanned/rigged asset scenes.
- `git diff --check`: passed. Existing unrelated local changes were preserved.
- Hand-driven navigation, all five stops, physical reaching, headset frame rate, motion comfort and real participant model output still need on-device acceptance testing.

`OVERHAUL_REVIEW.patch` records changes against the files as they existed before this task, so earlier unrelated local changes do not obscure this review. New test/guide/preview files are additional artifacts, not included in that patch.

### What still requires your input or hardware

- Actual participant export variants: use a consented local test export and inspect diagnostics; synthetic regression cases do not cover all platform schemas.
- Model accuracy: generate profiles and review category choices on an Apple Intelligence-capable device.
- Vision Pro: verify pinch steering, reaching the stop markers, text size, visual comfort, shadows and frame rate in each scene. The new eight-row store and shadow map need hardware profiling.
- Production character/product assets: this pass uses procedural figures, garments and generic label textures. No humanoid rigged USDZ models or real brand packaging were supplied. The existing asset package contains a robot and starter scenes, not supermarket shoppers. Those production assets would belong in `Packages/RealityKitContent/Sources/RealityKitContent/RealityKitContent.rkassets`, with their load/animation code replacing `makeNPC` and relevant product builders. They have not been fabricated or described as implemented.
- The missing PDF sections 7–8 cannot be implemented literally without readable source content. Existing audio and reasoning systems were retained and reused.

## Sources checked

Google export support: https://support.google.com/accounts/answer/3024190
Apple targeted 3D drag API: https://developer.apple.com/documentation/swiftui/draggesture/value/translation3d
Actual method availability was also checked by compiling against the installed visionOS SDK.
