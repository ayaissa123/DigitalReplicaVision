# Digital Replica Vision Pro — Project Notebook
*Prepared for Monday's supervisor meeting. Written assuming no prior knowledge of Swift, SwiftUI, visionOS, or the codebase. Code walkthroughs are kept at architecture/concept level with short reference snippets rather than line-by-line.*

---

## 1. Project Overview

### 1.1 What the project is
This is the **technical artefact** for the thesis *"AI-Generated Digital Replica: Public Perceptions of Algorithmic Identity Construction and Privacy Implications"* (UTS, Technology Research Methods 32932). It is a **visionOS app** ("DigitalReplicaVision") that runs on an **Apple Vision Pro** headset.

A participant uploads their own real data exports from Google, Facebook, Instagram, Twitter/X and LinkedIn. An **on-device AI model** reads that data and generates a fictional but plausible **"digital replica"** — an 11-category profile of who the AI thinks the participant is (purchasing habits, personality, politics, health, ethnicity, religion, etc.). The participant then puts on the headset and watches their replica act inside a **fully immersive virtual supermarket**, where the AI narrates, in real time, *why* it is making each choice, tying every decision back to specific pieces of the participant's real data.

Two paper surveys (before and after) measure how this experience changes the participant's trust in AI, sense of being accurately represented, comfort, and feeling of control over their own data.

### 1.2 What the app is trying to achieve
It is a **research instrument**, not a consumer product. Its job is to make an abstract idea — *"platforms build a hidden profile of you and act on it"* — visible, personal and immediate, so the study can measure the emotional and attitudinal effect of confronting that profile face to face.

### 1.3 What happens from start to finish (participant's journey)
1. **Home** — explains the study and the 5 steps below.
2. **Upload** — participant selects their export files (or one .zip) for each platform they have data from.
3. **Pre-survey** (paper) — participant fills in the paper pre-survey; in-app this is just a "Continue" gate.
4. **Profile generation** — the on-device AI reads the combined uploaded data and generates the 11-category digital replica.
5. **Scenario selection → Immersive experience** — participant chooses a scenario (currently only "Grocery Shopping" is enabled) and enters the fully immersive virtual supermarket, where their replica shops in 5 stages while the AI explains its reasoning.
6. **Post-survey** (paper) — same pattern, gated by a "Continue" button in-app.
7. **Delete Data** — researcher taps "Delete all data" in front of the participant; the app wipes every piece of that participant's data from memory so the device is clean for the next person.

### 1.4 Overall architecture (the shape of the app)
- A **SwiftUI window** with 5 tabs (Home, Upload, Profile, Experience, Delete) — this is what floats in front of the participant while they're not in the immersive scenario.
- A separate **Immersive Space** (`PersonaSpace`) — a full 3D scene that takes over the participant's whole field of view for the supermarket scenario, built with **RealityKit**.
- One shared object, **`AppState`**, holds *everything* about the current participant's session (their uploaded data, their generated profile, which screens they've completed) and every screen reads from and writes to it. Think of it as a whiteboard every screen can see and edit.
- A **Services** layer does the actual work: five **Parsers** (one per platform) turn raw export files into plain text, and **`PersonaEngine`** / **`ScenarioStep`** send that text to the on-device AI and get the replica's "thoughts" back.

```
Participant's files → Parsers → AppState.participantData → PersonaEngine (AI) → AppState.persona
                                                                                        │
                                                                                        ▼
                                                                     Immersive supermarket (ScenarioStep, AI again)
```

---

## 2. Technology Fundamentals

**Swift** — Apple's programming language. Statically typed (every value has a fixed, checked-at-compile-time type) and compiled (turned into fast native machine code before running, unlike Python which is interpreted). The whole app is written in Swift.

**SwiftUI** — Apple's *declarative* UI framework. Instead of writing step-by-step instructions for how to draw and update the screen (the older, "imperative" style), you describe *what the screen should look like for a given piece of data*, and SwiftUI automatically redraws it whenever that data changes. Every `View` in this app (`HomeView`, `ProfileView`, etc.) is written this way.

**visionOS** — Apple's operating system for the Vision Pro headset. It extends the iOS/SwiftUI programming model with **spatial computing**: apps can appear as floating windows anchored in the room around the user, or take over the user's entire vision as a fully **immersive space**.

**RealityKit** — Apple's 3D engine for AR/VR content (meshes, materials, lighting, physics, gestures). It is used here to physically build the virtual supermarket, its shelves, products, floating information panel, and buttons, and to detect the participant tapping (pinching) on them.

**Immersive space** — a special kind of SwiftUI `Scene` (`ImmersiveSpace`) that, once opened, replaces the participant's view of the real room with a fully rendered 3D environment. This app declares one, with the id `"PersonaSpace"`, and opens it with `openImmersiveSpace(id:)` when the participant launches a scenario.

**Apple Intelligence / Foundation Models** — Apple's on-device generative AI system. The `FoundationModels` framework gives the app direct access to a local large language model (accessed through `SystemLanguageModel` and `LanguageModelSession`) that runs entirely on the headset's own chip — no internet connection, no external server, no API key. This is what actually "thinks up" the digital replica and its reasoning.

**What an LLM is, in relation to this project** — a Large Language Model is a system trained to predict plausible text given an instruction and some context. In this app, the LLM is given (a) a written summary of the participant's real uploaded data and (b) a very specific instruction ("here is their data, describe their purchasing profile in this exact format"). It then *generates* an answer that sounds confident and specific — but it is an **inference**, not a verified fact. That distinction — real data in, fabricated-but-plausible profile out — is the whole point of the research.

**JSON, CSV and JS files** — three different plain-text data formats the export files arrive in:
- **JSON** (JavaScript Object Notation): nested key–value data, used by Google, Facebook and Instagram exports.
- **CSV** (Comma-Separated Values): a spreadsheet-style table as plain text; LinkedIn exports `Profile.csv` this way.
- **.js**: Twitter/X wraps its export in a JavaScript variable assignment (e.g. `window.YTD.tweets.part0 = [ ... ]`), which is *not* valid JSON on its own — the app has to strip that wrapper first (see §6).

**API — does this app use one?** No. There is **no network call anywhere in this app.** Parsing happens locally on the files the participant selects; the AI runs locally via Apple Intelligence. This is a deliberate design choice: nothing about a participant ever leaves the headset. This is the single biggest architectural difference from the earlier Python prototype (`privacy-persona-main`), which *was* a real client–server web app with a FastAPI backend API.

---

## 3. Project Structure

```
DigitalReplicaVision/
├── DigitalReplicaVisionApp.swift      → app entry point: declares the window + the immersive space
├── ContentView.swift                  → the 5-tab shell (Home / Upload / Profile / Experience / Delete)
├── Models/
│   └── AppState.swift                 → the single shared "whiteboard" object — all app data lives here
├── Services/
│   ├── Models/
│   │   └── PersonaEngine.swift        → the 11 AI prompts that build the digital replica
│   └── Parsers /
│       ├── GoogleParser.swift         → Search / YouTube / Maps
│       ├── FacebookParser.swift       → Likes, Posts, Ad Preferences, Off-Meta Activity
│       ├── InstagramParser.swift      → Topics
│       ├── TwitterParser.swift        → Tweets, Likes
│       └── LinkedInParser.swift       → Profile.csv
└── Views/
    ├── HomeView.swift                 → the study-overview screen
    ├── DesignSystem.swift             → shared colours, fonts, buttons ("Field" visual identity)
    ├── DeleteView.swift                → wipes all participant data at the end of a session
    ├── Upload/UploadedView.swift      → file picker + zip scanning + hands data to the Parsers
    ├── Profile/ProfileView.swift      → shows the generated replica, triggers PersonaEngine
    ├── Survey/PaperSurveyView.swift   → simple "Continue" gate either side of the paper surveys
    └── Scenarios/ScenarioView.swift   → scenario picker + the entire immersive supermarket (RealityKit)

Packages/RealityKitContent/            → a small local Swift package holding 3D assets (currently unused decorative content)
DigitalReplicaVisionTests/             → one placeholder auto-generated test file
```

### How the files talk to each other
There is no "messaging" system between files — everything communicates through **`AppState`**, which every view holds a reference to via `@EnvironmentObject`. The flow for a typical action is:

1. A **View** (e.g. `UploadedView`) reacts to a user action (selecting a file).
2. It calls a **Service** function (e.g. `GoogleParser.parseSearches(data)`) to do the actual work.
3. It writes the *result* into **`AppState`** (e.g. `appState.participantData.googleSearches = ...`).
4. Because `AppState`'s properties are `@Published`, *every* view watching `AppState` automatically refreshes to reflect the new value — no view ever needs to be told directly by another view.

This "one shared object, many observers" pattern replaces what the earlier Python prototype did with a SQLite database on the backend plus separate `useState()` hooks scattered across React components.

---

## 4. AppState.swift

This file is the **central data model** for the whole app — the whiteboard every screen reads and writes to.

**Swift building blocks used here:**
- **`struct`** — a simple, lightweight bundle of data (a "value type"). Cheap to copy, no shared identity. `ProfileCategory` and `PersonaProfile` are both structs — small labelled containers of information.
- **`enum`** — a fixed, named list of choices. `AppTab` is a small enum listing the 5 possible tabs; `ScenarioType` lists the available immersive scenarios.
- **`class`** — like a struct, but a **reference type**: multiple parts of the app can hold onto the *same* instance and see each other's changes. `AppState` is a class specifically so every screen shares one single live object rather than separate copies.
- **`@Published`** — a property wrapper that means "whenever this value changes, automatically tell every view that's watching it to redraw." Every important piece of session state in `AppState` is marked this way.
- **`ObservableObject`** — a protocol (a promise a type makes) that says "I contain `@Published` properties views can subscribe to." `AppState` conforms to it.
- **`@MainActor`** — an annotation guaranteeing that all the code inside runs on the app's main thread, which is required for anything that touches the UI. It exists because the AI calls in `PersonaEngine` complete *asynchronously* (in the background) and the app needs a safe, guaranteed way to update the screen once they're done.

**Key data types:**
- **`ParticipantData`** — the "inbox" for everything a participant uploads: one array of plain strings per data source (e.g. `googleSearches`, `facebookLikes`, `twitterTweets`). It also has a function, `combinedSummary()`, that squashes all of these arrays into a single paragraph of text — this paragraph is exactly what gets sent to the AI later.
- **`PersonaProfile`** — the finished digital replica: a list of `ProfileCategory` objects.
- **`ProfileCategory`** — one section of the replica (e.g. "Purchasing Behaviour"), holding just a `title` and the AI-generated `content` text for that section.

### How participant data travels through the app
```
Uploaded file (raw bytes)
   → Parser (turns it into plain strings)
   → AppState.participantData  (one array per source)
   → combinedSummary()          (squashed into one paragraph)
   → PersonaEngine               (sent to Apple Intelligence, once per category)
   → AppState.persona            (the finished 11-category PersonaProfile)
   → ProfileView / ScenarioStep  (displayed, and reused as context for the supermarket reasoning)
   → DeleteView.resetAll()       (wiped back to empty at the end of the session)
```

`AppState` also holds a set of plain **boolean progress flags** (`hasUploadedData`, `hasGeneratedProfile`, `hasCompletedScenario`, `hasCompletedPreSurvey`, `hasCompletedPostSurvey`) that act as **gates**, controlling which screen the participant is allowed to see next (see §11).

---

## 5. Data Upload System

- **How the participant selects files** — `UploadedView` uses SwiftUI's `.fileImporter`, the standard system file-picker sheet, restricted to `.zip`, `.json`, `.csv` and plain-text files.
- **How `.zip` files are opened** — via a third-party library called **ZIPFoundation**. When the participant picks a `.zip` (e.g. their whole Google Takeout export), the app opens it as an `Archive` and looks *inside* it for entries whose file path matches each expected export file, without ever fully unzipping it to disk.
- **How the app identifies which file belongs to which platform** — each `DataSource` case (e.g. `.googleSearch`, `.facebookLikes`) has a `matches(archivePath:)` function that checks the filename and enclosing folder names against known patterns (e.g. a file ending in `.json` sitting inside a folder containing "search" is assumed to be the Google Search export).
- **Security-scoped resources** — visionOS/macOS sandboxes apps so they can't read arbitrary files on disk. When the participant picks a file via the system picker, the app is granted *temporary* permission to read that one file/folder. The code must explicitly call `url.startAccessingSecurityScopedResource()` before reading it and `stopAccessingSecurityScopedResource()` when done — otherwise reading the file would fail or leak access.
- **`Data`** — Swift's basic type for a raw sequence of bytes. A file is read into a `Data` value before anything is done with it.
- **`URL`** — a value representing a file's location (a path or link), used to refer to the file the participant picked before it's actually read.
- **`ZIPFoundation`** — the Swift package used to read `.zip` archives entry-by-entry, chosen because it needs no external tools and works entirely in-process on-device.

---

## 6. Every Parser

All five parsers live in `Services/Parsers /` and share the same shape: a `static func` that takes raw `Data` in and returns an array of plain `String`s out, which then get stored into `AppState.participantData`.

| Parser | Input file(s) | What it extracts | Notable Swift concepts |
|---|---|---|---|
| **`GoogleParser`** | `My Activity.json` (Search / YouTube / Maps folders) | Search queries, YouTube video titles watched, place names visited. All three actually read the *same* Google Takeout file format — a single shared `extract()` helper filters by the entry's `"header"` field ("Search", "Youtube", "Maps"). | `JSONSerialization`, `guard let`, `compactMap` |
| **`FacebookParser`** | `likes_and_reactions_1.json`, `your_posts*.json`, `ad_preferences.json`, `your_activity_off_meta*.json` | Page/post likes (filtered to genuine reaction types), the participant's own post text, Facebook's own inferred ad-interest labels, and which outside apps/websites reported activity back to Facebook. Considered the richest data source in the study. | Regular expressions (`NSRegularExpression`), nested dictionary walking |
| **`InstagramParser`** | `your_topics.json` | The list of interest "topics" Instagram's own algorithm has already assigned the participant — i.e. Instagram's own profile of them, four JSON levels deep (`topics_your_topics → string_map_data → Name → value`). | Optional chaining (`?`) |
| **`TwitterParser`** | `tweets.js`, `like.js` | Full text of the participant's own tweets, and full text of tweets they liked. | Must first **strip a JavaScript variable-assignment wrapper** (`window.YTD.tweets.part0 = [...]`) before the content is valid JSON — done by a shared private `stripJSAndParse()` helper. Note the two files use *different* field names for the same concept (`full_text` vs `fullText`) — a subtle trap the parser has to know about. |
| **`LinkedInParser`** | `Profile.csv` | Headline, summary and industry from the single data row of the CSV export. | Manual CSV parsing that correctly handles commas *inside* quoted fields; case-insensitive column lookup by header name. |

Each source's output ends up as one entry in `combinedSummary()` (§4) — e.g. `"Facebook likes: Coffee, Running, ..."` — which is the only thing that ever reaches the AI. The AI never sees the raw JSON/CSV files directly.

---

## 7. PersonaEngine.swift — Building the Digital Replica

This is the most important file for the research question: it is where the participant's real data becomes the AI's **fabricated-but-data-grounded** picture of who they are.

**How it works, conceptually:**
1. A fixed list of **11 categories** is hard-coded, each with its own carefully engineered prompt (Purchasing Behaviour, Education, Employment, Economic Categories, Personality, Location Categories, Medical Conditions, Political Affiliation, Ethnic Categories, Religion, Others).
2. Every prompt contains the placeholder text **`{DATA}`**. Before a prompt is sent, that placeholder is replaced with the participant's `combinedSummary()` string from `AppState.participantData` — i.e. the actual (parsed, summarised) content of what they uploaded.
3. Each prompt also gives the AI a **strict output contract**: exact bold section headings to use, how many bullet points, which fixed list of labels to choose from (e.g. political leaning, religion, personality traits), and explicit instructions like *"No disclaimers. No reasoning. Never say Not specified."* — this forces the model to always commit to a confident-sounding, specific answer rather than hedge.
4. **`LanguageModelSession`** — this is the object that actually talks to Apple Intelligence. A single session is created once per profile generation, and `session.respond(to: prompt)` is called once per category — **11 separate AI calls in total**, one per section, run one after another in a loop.
5. Before generating anything, the code checks `SystemLanguageModel.default.availability` — Apple Intelligence might be unavailable (device not eligible, feature turned off in Settings, or the on-device model still downloading), and the app surfaces a clear message for each case instead of crashing.
6. A `progress` callback is passed in and called before each category (`"Generating Purchasing Behaviour... (1/11)"`), which is what drives the loading spinner text seen on the Profile screen.
7. All 11 results are collected into one `PersonaProfile`, which becomes `AppState.persona`.

**Why multiple separate prompts instead of one big one?** Keeping each prompt focused on a single, narrow topic with its own strict format keeps each individual response short, consistent and easy to display in its own tab, and lets the UI show granular progress ("6 of 11 done") rather than a single long wait with no feedback.

**Relationship to the earlier Python prototype:** the original prototype ran a locally-hosted **Llama 3.2** model on a GPU server, plus separate classical machine-learning models (see §14 background), and used FAISS vector search to retrieve relevant chunks of data before each prediction. This Swift version replaces *all* of that with Apple Intelligence running directly on the headset — no GPU, no server, no retrieval step, just the whole combined summary dropped straight into each prompt. The 11 prompt *topics and formats* are carried over near-verbatim from the Python version's prompt strings, but the underlying model and the fact that it now runs fully on-device are new.

---

## 8. Profile Screen

`ProfileView` uses a **`NavigationSplitView`** — a sidebar-plus-detail layout (list of the 11 category titles on the left, the selected category's content on the right).

- **While generating**: shows a spinner and the live `loadingMessage` text from `PersonaEngine`'s progress callback.
- **Before generating**: shows a "Generate profile" button (disabled until data has actually been uploaded), which calls `PersonaEngine.generatePersona(...)` inside an `async` `Task`.
- **After generating**: the sidebar lists every `ProfileCategory` in `appState.persona.categories`; tapping one selects it via a `Binding` that reads/writes `appState.selectedProfileCategory` — stored in `AppState` (rather than a purely-local `@State`) specifically so the selection is properly reset by `DeleteView` between participants (see the comment in `AppState.swift`, §4).
- The category's `content` text is rendered with `Text(.init(cat.content))`, which tells SwiftUI to interpret the `**bold**` markdown-style formatting the AI was instructed to produce, rather than showing the literal asterisks.
- **Error handling**: if generation throws (e.g. Apple Intelligence unavailable), the error's message is placed into `appState.errorMessage`, which `ContentView` (§3) turns into a system alert dialog shown over whichever tab is active.

---

## 9. Vision Pro Experience — Concepts

The supermarket scenario is built with **RealityKit**, inside a SwiftUI `RealityView`, which has two closures: one that **builds** the scene once, and one that **updates** it whenever the app's state changes (e.g. moving to the next reasoning step).

Key RealityKit concepts used, at a conceptual level:

- **Entity** — the basic building block of a RealityKit scene; an empty "node" in 3D space that things can be attached to (a container with a position, used purely for organisation, e.g. `run` in the shelf-building code, or the lighting "root").
- **`ModelEntity`** — an `Entity` that actually has a visible shape (a *mesh*) and appearance (*materials*). Every physical thing you can see — a shelf board, a product box, a wall, a text label, a button — is a `ModelEntity`.
- **Meshes** — the literal 3D shape data. This app only uses simple generated shapes: `.generateBox` (shelves, product boxes, buttons, the floating info panel), `.generatePlane` (floor tiles, walls, ceiling, product price labels), and `.generateText` (all on-screen words — titles, reasoning text, button labels — are actually built as extruded 3D letter shapes, not flat 2D text).
- **Materials** — how a mesh's surface looks. Only `SimpleMaterial` is used here, given a flat colour (`UIColor`) and whether it's metallic; there are no textures/photos in this scene, it is entirely built from coloured geometric primitives.
- **Lighting** — `DirectionalLightComponent` (one strong "sun-like" light aimed into the store) plus several `PointLightComponent`s spaced down the length of the store to keep it evenly lit — without these, the RealityKit scene would render pitch black.
- **Coordinates** — RealityKit positions everything in **metres**, using an `(x, y, z)` `SIMD3<Float>` value: `x` is left/right, `y` is up/down, `z` is forward/back (negative `z` = further away from the participant). All the shelf, wall and panel positions in the code are literal real-world distances in metres from the participant's starting point.
- **Collision shapes** — invisible 3D "hitboxes" (`entity.generateCollisionShapes(recursive: false)`) added only to the two interactive buttons (End / Next), so the system knows a tap has actually landed on that object.
- **Gestures** — a single `TapGesture().targetedToAnyEntity()` is attached to the whole `RealityView`; when the participant pinches (the visionOS equivalent of a tap) while looking at an entity with a collision shape and an `InputTargetComponent`, `handleTap(entityName:)` fires and checks *which* button was hit by name (`"EndButton"` / `"NextButton"`).
- **Immersive space** — see §2; this whole scene only exists inside the `PersonaSpace` immersive space, which is opened from `ScenariosMenuView` and closed again (`dismissImmersiveSpace()`) when the experience ends.

### The virtual supermarket itself
`buildStore()` constructs, entirely from primitive shapes: a checkerboard-tiled floor, a ceiling, three walls, ceiling light strips, and **two long shelf runs** (built once by a shared `makeShelfRun()` helper and reused for both sides of the aisle to avoid duplicating the same code twice) — each shelf run has 8 shelving units, 4 boards per unit, coloured "product" boxes with little price-tag-style labels, and a large 3D category sign ("PANTRY & SNACKS" / "DAIRY & BEVERAGES") floating above it.

Floating in front of the participant is the **main panel** (a dark semi-transparent box) that shows the current reasoning step's title and text, a small **step badge** above it ("Step 2 of 5"), and two **buttons** below it (red "END EXPERIENCE", green "NEXT →" / "FINISH"). All of this text is regenerated from scratch (`panel.children.removeAll()` then rebuilt) every time the state changes, rather than being permanently placed and just edited.

---

## 10. ScenarioStep

`ScenarioStep` is the second, separate place the AI is used (distinct from `PersonaEngine`'s 11 category prompts).

- **How the AI generates the five pieces of reasoning**: once the immersive space opens, `ImmersiveExperienceView.onAppear` kicks off `ScenarioStep.generate(for:profile:)`, which makes **5 more AI calls**, one per stage of the shopping trip: *Entering the Store, Selecting Products, Brand Decisions, Economic Profiling, What the Algorithm Knows*.
- **How the profile is supplied to the model**: unlike `PersonaEngine` (which only ever sees the raw uploaded-data summary), each of these 5 prompts is given the **entire already-generated 11-category persona profile** as context (`profile.categories.map { "\($0.title): \($0.content)" }`), and is asked to justify a specific in-store decision by referencing *specific fields already in that profile* (e.g. "reference their location history or economic category"). This is the layer that turns a static profile into something that looks like live algorithmic reasoning.
- **How the generated text appears inside the Vision Pro environment**: each `ScenarioStep`'s `title` and `reasoning` string is turned into 3D text meshes (§9) and placed onto the floating panel; tapping "NEXT →" advances `currentStep`, which the `update` closure notices and re-renders the panel with the next step's text.
- Note: the file also still contains a large **commented-out earlier version** of `ScenarioStep.generate` (a 5-item, slightly differently-worded prompt set for a more generic version of the scenario) left in place above the active code — a leftover from development worth being aware of if the professor asks about it (see §14).

---

## 11. Participant Flow

The full sequence is enforced entirely by the boolean flags on `AppState` (§4), checked in order inside `ScenariosMenuView`'s `body`:

1. **Home** — always available, informational only.
2. **Upload** — free at any time; sets `hasUploadedData = true` once the participant taps "Continue to profile".
3. **Pre-survey** — the "Experience" tab shows the pre-survey gate *until* `hasCompletedProfile` is true **and** the participant hasn't yet completed the pre-survey; tapping Continue sets `hasCompletedPreSurvey = true`.
4. **Profile generation** — happens on the separate Profile tab; must complete before the Experience tab will move past its "generate your profile first" message.
5. **Immersive experience** — once profile + pre-survey are both done, the scenario picker appears; launching it opens the immersive space (§9–10) and eventually sets `hasCompletedScenario = true`.
6. **Post-survey** — shown automatically once the scenario is complete but the post-survey isn't; Continue sets `hasCompletedPostSurvey = true`.
7. **Delete** — always available as its own tab; wipes everything via `AppState.resetAll()` and automatically returns the app to the Home tab after a short confirmation animation, ready for the next participant.

This ordering guarantees a participant can't accidentally see the immersive scenario before completing the pre-survey, or leave the post-survey unfilled.

---

## 12. Testing

**What currently exists**: exactly one test file, `DigitalReplicaVisionTests.swift`, containing a single **empty, auto-generated placeholder test** (`@Test func example()` with no actual assertions) — the default file Xcode creates for every new project. Effectively, **no real tests exist yet.**

**What isn't tested**: none of the parsers, `PersonaEngine`'s prompt substitution, the zip-scanning file-matching logic, the `AppState` reset logic, or any of the RealityKit/immersive code have automated tests.

**What to tell the professor**: this is an honest, known gap — worth framing as *"the project currently relies on manual, on-device testing rather than automated unit tests; the parsers in particular (§6) would be strong, low-risk candidates for unit tests since they're pure functions with no UI or AI dependency — given sample export data, their output is fully predictable."*

---

## 13. Git / Project History

The repository has **5 commits** total:

1. **`Initial Commit`** — Xcode's own default template for a new visionOS app (a basic window, a placeholder `ImmersiveView`, a toggle button, default assets). None of the actual research app existed yet.
2. **`Fix immersive session state, redesign UI, add zip import support`** — by far the largest commit. This is where almost the entire real application was written in one pass: `AppState`, `PersonaEngine` and all 11 prompts, all 5 parsers, `DeleteView`, the real `UploadedView` (including zip support), and the first working version of `ScenarioView`.
3. **`Rework visual identity, fix layout fill, and fix device-only failures`** — introduced the "Field" design system (§ DesignSystem.swift — the warm stone/plum colour palette, serif display font, custom button styles) across every screen, and fixed bugs that only showed up on **real Vision Pro hardware but not in the simulator** (a common visionOS pitfall — layouts and immersive-space behaviour can differ between the simulator and a physical device).
4. **`Fix immersive space failing to launch on device`** — a small, targeted fix to `DigitalReplicaVisionApp.swift` and `Info.plist` to resolve the immersive space failing to open specifically on the physical headset.
5. **`Narrow to a single scenario and instrument immersive launch for debugging`** — the most recent commit; reduced `ScenarioType` down to only the Grocery Shopping scenario (other scenarios described in the research paper, like buying coffee or consuming media, are not currently implemented — see §14), and added `print()` debug logging around `openImmersiveSpace` to help diagnose launch issues.

**Useful narrative if asked "how did you build this?"**: *"I started from Apple's default visionOS project template, then ported the logic from an earlier Python/React prototype (parsers and AI prompts) into Swift in one large pass, and spent the following commits mainly on visual polish and fixing discrepancies between how the app behaved in Apple's simulator versus on the real headset — which is a very common visionOS development issue since the simulator can't fully emulate hand-tracking, real-world passthrough, or on-device Apple Intelligence."*

---

## 14. Important Issues / Limitations

**Things that work**: the full upload → parse → generate profile → immersive supermarket → delete pipeline runs end-to-end, fully on-device, with no network calls.

**Things that are incomplete**
- Only **one scenario** (Grocery Shopping) is actually enabled, even though `ScenarioType` and the UI (`ScenarioCard`) are built to support more, and the research paper's methodology describes participants choosing between multiple scenarios (grocery shopping, buying coffee, consuming media).
- `PaperSurveyView` doesn't contain the actual survey questions — it's only a "Continue" gate. The real survey questions live entirely on paper (the two `.docx` files), outside the app.
- There is a large block of **dead/commented-out code** in `ScenarioView.swift` — an earlier version of `ScenarioStep.generate` left in place above the active implementation.
- **No automated tests** (§12).

**Things that could cause problems**
- The `matches(archivePath:)` file-detection logic in `UploadedView` relies on filename/folder-name pattern guessing. If a platform changes its export file naming (which social platforms do periodically), a source could silently fail to be detected, and the participant would get no error — it would simply not appear as "Loaded".
- Apple Intelligence availability is a hard dependency — profile and scenario generation cannot run at all on a device that doesn't support it, has it disabled, or is still downloading the model, and there is no offline fallback.
- Data deletion (`resetAll()`) resets the in-memory `AppState` object's properties. It's worth being able to confirm, if asked, exactly what happens to the original files the participant selected (e.g. are they only ever read, never copied to app storage — this should be checked and confirmed before Monday, since it directly matters for the ethics claims in the paper).

**Things that don't quite match the research proposal**
- The proposal describes **four** scenario types, each testing a different kind of inference (preferences, routines, social affiliations); the app implements one.
- The proposal's data-protection claims (§ "Data protection is uncompromising... Immediately after the experiment, all personal data is deleted in the participant's presence") map to `DeleteView`/`resetAll()` — good to be able to demonstrate this live.

**Things I think you should be prepared to explain**
- Why the prompts explicitly forbid the AI from saying "not specified" and force a confident answer for *every* category, even sensitive ones (sexual orientation, religion, ethnicity, medical conditions, credit risk, vaccine attitude) — this is a deliberate methodological choice (to simulate how algorithmic systems assert confident-sounding inferences even from thin data) but it is also the single most ethically sensitive part of the whole prompt design, and is very likely to come up.
- Why the AI is instructed with "This person is in Australia" baked directly into most prompts, rather than inferred.

---

## 15. Professor Meeting Preparation

**What you should be able to explain without looking at your notes**
- The end-to-end participant journey (§1.3) and why each step exists.
- What "digital replica" actually is: a fabricated, LLM-generated inference from real data — not a verified profile.
- That everything runs on-device via Apple Intelligence, with no server and no data leaving the headset — and why that matters for the ethics of the study.
- How the 11-category profile becomes the 5-step supermarket reasoning (i.e., the profile is fed back into the AI as context, §10).

**Likely technical questions**
- "Why only one scenario, when the paper describes several?"
- "What happens to a participant's data if the app crashes mid-session — is it definitely gone?"
- "How do you know the AI's output is internally consistent across the 11 categories (e.g. doesn't contradict itself)?" — worth being honest that there's no consistency-checking between the 11 separate calls.
- "Why on-device Apple Intelligence instead of the Llama 3.2 setup from your earlier prototype?" — privacy, no server cost/latency, no internet dependency, but a smaller/less controllable model than a self-hosted Llama.
- "How is file-type detection handled if a participant uploads data from a platform in a language other than English, or if the platform has changed its export format?"

**Questions you should ask him**
- Is the current single-scenario implementation acceptable for the study as submitted, or does the paper's claim of multiple scenarios need to be revised (or the app extended) before data collection begins?
- Does the ethics approval already on file cover the specific sensitive categories the AI is prompted to infer (sexual orientation, religion, ethnicity, medical/health conditions, credit risk)?
- Is a lack of automated tests acceptable for a research prototype at this stage, or is it expected before participant sessions start?
- Should the pre/post paper surveys eventually be digitised into the app itself, or is the current paper-plus-gate approach intentional?

**What to demonstrate**
- A live run-through: upload a small sample data export (there is a `sample data` folder in the earlier prototype repo you could reuse for realistic test files) → generate the profile → launch the grocery scenario → step through the 5 reasoning stages → end the experience → Delete Data.

**Things you currently don't know and should be honest about**
*(Fill this in yourself before Monday — a few starting prompts based on what the code review surfaced: Do you know exactly what happens to the original picked files after `stopAccessingSecurityScopedResource()` is called — are they ever copied anywhere by the OS? Have you tested what happens if Apple Intelligence is mid-download on the day of a real session? Do you have a plan for the other scenarios described in the proposal?)*

---

## 16. Glossary

| Term | Plain-English meaning |
|---|---|
| **Swift** | Apple's programming language used to write this whole app. |
| **SwiftUI** | Apple's toolkit for building the on-screen interface by describing what it should look like, not how to draw it step by step. |
| **visionOS** | The operating system that runs on the Apple Vision Pro headset. |
| **RealityKit** | Apple's engine for building and rendering interactive 3D scenes (used for the supermarket). |
| **Immersive space** | A full-vision 3D scene that replaces what the participant sees of the real room. |
| **Apple Intelligence / Foundation Models** | Apple's built-in, on-device AI system that can generate text locally, with no internet connection. |
| **LLM (Large Language Model)** | An AI system that generates plausible text based on an instruction and some input — it predicts, it doesn't "know" or verify facts. |
| **JSON** | A common structured plain-text data format, used by most of the export files. |
| **CSV** | A plain-text table format (like a simple spreadsheet), used by the LinkedIn export. |
| **API** | A defined way for one program to talk to another over a network (this app deliberately uses none). |
| **struct** | A simple bundle of related data, copied by value. |
| **class** | Like a struct, but shared by reference — multiple parts of the app can point at and modify the exact same instance. |
| **enum** | A fixed list of named options. |
| **`@Published`** | Marks a property so that any change to it automatically refreshes every screen watching it. |
| **`ObservableObject`** | A type that can be "watched" by SwiftUI views for changes. |
| **`@MainActor`** | Guarantees code runs on the main thread, required for anything touching the screen. |
| **`Data`** | Swift's type for raw file bytes. |
| **`URL`** | A reference to a file's location. |
| **Security-scoped resource** | Temporary, explicit permission to read a specific file the user picked, required by the OS sandbox. |
| **ZIPFoundation** | The library used to read `.zip` archives without fully extracting them. |
| **`Entity` / `ModelEntity`** | The basic 3D objects in a RealityKit scene; `ModelEntity` is one that's actually visible. |
| **Mesh** | The literal 3D shape data of an object. |
| **Material** | How a 3D surface looks (colour, shininess). |
| **Collision shape** | An invisible "hitbox" that lets the system detect a tap/pinch on an object. |
| **`SIMD3<Float>`** | A single (x, y, z) point or direction in 3D space. |
| **Async / `await`** | Swift's way of writing code that waits for something slow (like an AI response) without freezing the app. |
| **`@Published` progress flags** | The `hasX` booleans in `AppState` that gate which screen the participant can reach next. |

---

## Appendix — Background: the earlier `privacy-persona-main` prototype
Included briefly, as context for where this Vision Pro app's logic came from.

Before the Vision Pro app, the same idea existed as a conventional **web app**: a **React** frontend (`frontend/`) talking to a **Python FastAPI backend** (`backend/`) over a real network API, storing uploaded data in a local **SQLite** database. Instead of a single general-purpose LLM doing everything, the backend combined several separate, purpose-built pieces:
- Classical **machine-learning models** per platform — e.g. an SVD/embedding-based model over Facebook Page Likes, Big-Five personality classifiers trained on Facebook status updates, MBTI-style classifiers trained on tweets, and LinkedIn-based intelligence/narcissism estimators — each loaded from pre-trained model files (`.pkl` / `.joblib`).
- A locally-hosted **Llama 3.2** model (`personality.py`) for the free-text profile descriptions, the direct ancestor of `PersonaEngine.swift`'s 11 prompts.
- A `mega_parser.py` that dispatched each uploaded file to the right platform-specific parser by category/filename — the direct ancestor of `UploadedView`'s `DataSource.matches(archivePath:)` logic and the 5 Swift parsers in §6.

The Vision Pro app **replaces the entire client–server architecture and all of the separate ML classifiers with a single on-device LLM (Apple Intelligence)** plus hand-written parsers, and adds the entirely new immersive supermarket scenario, which had no equivalent in the web prototype at all.
