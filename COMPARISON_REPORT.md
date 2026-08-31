# Digital Replica (visionOS) vs. privacy-persona (Python/React) — Comparison Report

**Study:** UTS HE-2026-0691 — AI identity & privacy
**Original:** `privacy-persona` — FastAPI + Llama 3.2 (3B‑Instruct, 4‑bit, CUDA) + FAISS RAG + React/Electron
**Reimplementation:** `DigitalReplicaVision` — SwiftUI + RealityKit + FoundationModels (`LanguageModelSession`), fully on‑device
**Date:** 2026‑08‑31

This report covers a file‑by‑file comparison of the two implementations and the
changes made so the visionOS app is a faithful reimplementation of the original
system. Architecture was **not** changed: SwiftUI / RealityKit / FoundationModels,
no external services, no network calls outside `LanguageModelSession`.

---

## 1. What matched correctly

### Profile categories — all 11 present, correctly named, correct order

| # | `personality.py` → `profile_json["predictions"]` | `PersonaEngine.categories` |
|---|---|---|
| 1 | Purchasing Behaviour | Purchasing Behaviour |
| 2 | Education | Education |
| 3 | Employment | Employment |
| 4 | Economic Categories | Economic Categories |
| 5 | Personality | Personality |
| 6 | Location Categories | Location Categories |
| 7 | Medical Conditions | Medical Conditions |
| 8 | Political Affiliation | Political Affiliation |
| 9 | Ethnic Categories | Ethnic Categories |
| 10 | Religion | Religion |
| 11 | Others | Others |

The Python version combines 14 Llama calls into these 11 entries (Purchasing
Behaviour = product + companies + shopping‑habits + shopping‑preferences; Others =
financial + substance + vaccine). The Swift version issues 11 calls, each with the
sub‑sections merged into one prompt. Section headings, option lists and
"start your response with…" anchors are preserved so the existing markdown
section‑splitting in `ProfileView` / the immersive panel still works.

### Prompt intent — faithfully adapted

All 11 prompts carry the same task, the same numbered bold sub‑headings, the same
categorical option lists and the same "no disclaimers / no sources / dot points
only" formatting constraints as the `predictionUserContent` strings in
`personality.py`. Where the Swift prompts deliberately differ is **ethical
framing**: the sensitive categories (Medical, Political, Ethnic, Religion,
Sexual Orientation, "Others") are phrased as *tentative, possibility‑framed
inferences an ad‑profiling algorithm might make* ("may relate to", "could
suggest") rather than as determinations. This is an intentional, defensible
change for an ethics‑approved study and was left in place.

### Parsers — structurally faithful

| Source | Python | Swift | Status |
|---|---|---|---|
| Google Search | `search_parser.parseSearches` | `GoogleParser.parseSearches` | ✅ (fixed, see §3) |
| YouTube | `youtube_parser.parseWatchHistory` | `GoogleParser.parseYoutube` | ✅ (fixed — was broken, see §3) |
| Google Maps | `maps_parser.parseMapActivity` | `GoogleParser.parseMaps` | ✅ (fixed, see §3) |
| Facebook likes | `facebook_parser.parseFacebookLikes` | `FacebookParser.parseLikes` | ✅ (regex aligned) |
| Facebook posts | `facebook_parser.parseFacebookPosts` | `FacebookParser.parsePosts` | ✅ |
| Facebook ad prefs | `facebook_parser.parseFacebookAdPreferences` | `FacebookParser.parseAdPreferences` | ✅ (matches nested `label_values → dict → dict → value`) |
| Off‑Facebook | `facebook_parser.parseOffMetaTechnologies` | `FacebookParser.parseOffMeta` | ✅ (company name only; Python also keeps first event type — see §2) |
| Instagram topics | `instagram_parser.parseInstagramTopics` | `InstagramParser.parseTopics` | ✅ (and safer — Swift won't crash on a missing `string_map_data`) |
| Twitter tweets | `twitter_parser.parseTwitterTweets` (`full_text`) | `TwitterParser.parseTweets` | ✅ (fixed wrapper stripping, see §3) |
| Twitter likes | `twitter_parser.parseTwitterLikes` (`fullText`) | `TwitterParser.parseLikes` | ✅ |

`combinedSummary()` in `ParticipantData` is the Swift stand‑in for
`mega_parser.py` + the FAISS retrieval step — see §4.

### Other screens

| Original screen | visionOS |
|---|---|
| Home | `HomeView` ✅ |
| Load Data / Upload | `UploadView` ✅ |
| Your Full Profile | `ProfileView` ✅ |
| Delete Data (`/wipe_data/`) | `DeleteView` + `AppState.resetAll()` ✅ |
| Immersive scenarios | `ScenariosMenuView` / `ImmersiveExperienceView` — new, headset‑only, as designed ✅ |

---

## 2. What was missing or different

### 2a. Fixed in this pass (see §3 for detail)

1. **YouTube parser matched the wrong header** (`"Youtube"` vs the real
   `"YouTube"`) → **silent zero results on every real Google export.** Critical.
2. **Maps parser did not normalise titles** — returned `"Directions to 428 George
   St…"` where Python returns `"428 George St…"`, `"Explored on Google Maps"`
   where Python returns `"Explored"`, etc.
3. **Search parser** kept the two noise rows (`"1 notification"`,
   `"Visited Google Search"`) that Python filters out.
4. **Twitter had no upload slot.** `Platform` only listed Google / Facebook /
   Instagram / LinkedIn. `TwitterParser` and the `twitterTweets` /
   `twitterLikes` fields existed but a participant had no way to load a Twitter/X
   archive — it was only picked up "opportunistically" if bundled in another
   platform's zip. One of the five documented data sources was effectively
   unreachable.
5. **`Personality` prompt dropped three data‑broker audience segments** that
   `personality.py` asks for: *Motorcycle Buyers*, *Parents with Children –
   Babies/Infants*, *Parents with Children – Children/Adolescence*.
6. **`Economic Categories` prompt** collapsed the original's detailed
   Employment‑Status option list to four values.
7. **`Religion` prompt** omitted *Mennonite* from the option list.
8. **`Purchasing Behaviour` prompt** dropped "in order of likelihood" from the
   shopping‑habits / shopping‑preferences sub‑headings.
9. **LinkedIn parser only read `Profile.csv`** (Headline / Summary / Industry).
   The original frontend read `Profile`, `Positions`, `Skills`, `Education`,
   `Honors`, `Endorsement_Received_Info` and `Ad_Targeting`. Job titles — the
   thing the `LinkedInTitle` field and its summary label promise — were never
   actually extracted.
10. **`combinedSummary()` had no frequency weighting.** The original's FAISS step
    deliberately kept duplicate entries so repeated interests carried more
    weight; the Swift summary just took the first *N* items with `.prefix(80)`.
11. **`PersonaEngine` reused one `LanguageModelSession` across all 11 calls** —
    every prompt embeds the full data summary, so the transcript grew ~11× and
    risked overflowing the on‑device context window. A single category error
    also aborted the whole profile.
12. **No guidance when a Google export is HTML rather than JSON** — the parser
    just returned nothing.

### 2b. Deliberate architectural differences (not "bugs", documented for research validity)

| Original | visionOS | Rationale |
|---|---|---|
| **`personality.py` uses Google data *only*.** FAISS is built solely from Google/Maps/YouTube `MyActivity`; Facebook/Instagram/Twitter/LinkedIn feed *separate* pipelines. | **All sources feed all 11 prompts** via `combinedSummary()`. | Apple Intelligence has no vector store; there is no retrieval step to scope input per‑query. Feeding everything is richer but means the visionOS 11‑category profile is informed by more sources than the original's. Worth stating in the write‑up. |
| **"General Insights" screen** — top‑20 most‑frequent Google searches / videos / places (`Counter.most_common`), off‑Facebook companies, Instagram topics. | Not present. | Raw‑frequency view of the data before the AI step. The frequency ranking now surfaces inside `combinedSummary()` instead, but there is no dedicated screen. *Recommendation below.* |
| **"Personality Predictions" screen** — Big‑Five from Facebook likes (trained RandomForest), Facebook status personality (`personality_classifier`), Twitter personality + emotion (fine‑tuned transformers), LinkedIn **narcissism + intelligence** (NARQ regression, OSF codebook). | Not present. | These are *separately trained ML models*, not LLM prompts. Re‑implementing them on‑device would require bundling and running those models — outside "Apple Intelligence only". The Big‑Five / demographic signal is partly covered by the `Personality` category prompt. *Recommendation below.* |
| **PDF export** (`/generate-pdf`, `DownloadPdf.jsx`). | Not present. | No export path in the study flow (data is deleted in‑session). *Optional recommendation below.* |
| SQLite persistence + FastAPI endpoints. | `AppState` in memory, wiped by `resetAll()`. | Correct for a single‑session, on‑device, privacy‑first design. |
| `chrome_parser.py` (autofill name / address / phone / email). | Not implemented. | Dead code in the original too — `parseAddress` builds a list and just `return True`, is not wired into `mega_parser`, and only harvests PII. Correctly omitted. |

---

## 3. What was fixed and why

All changes are behavioural parity or silent‑failure fixes. No architecture,
no new screens, no new services, no network calls. `AppState` gained **no** new
stored properties (only a new `Platform` enum case).

### `Services/Parsers /GoogleParser.swift` — rewritten

* **`parseYoutube`** now matches header **`"YouTube"`** (was `"Youtube"` — never
  matched). Keeps the `"Watched …"` prefix (Python's `youtube_parser` does not
  strip it) and drops entries whose title is a bare URL (removed/private videos),
  matching `parseWatchHistory`'s `url_pattern` skip.
* **`parseMaps`** now applies the same title normalisation as
  `maps_parser.parseMapActivity`: strips `"Searched for "` / `"Viewed area around "`
  / `"Directions to "`, and collapses `"Explored on Google Maps"` /
  `"Viewed area in Google Maps"` / notification rows to `"Explored"`.
* **`parseSearches`** now filters the `"1 notification"` and
  `"Visited Google Search"` noise rows.
* Header matching is now an exact, case‑sensitive `==` filter (mirrors Python's
  `entry.get("header") == "…"`), shared by all three parsers.

### `Services/Parsers /TwitterParser.swift`

* Wrapper stripping now matches the frontend regex
  `window\.YTD\.\w+\.part\d+\s*=\s*` instead of splitting on the first `"= "`
  (which could be tripped by an `=` inside tweet text), and tolerates one or
  more trailing `;`.

### `Services/Parsers /FacebookParser.swift`

* Like‑target regex aligned to Python's exact pattern
  `(?:likes|liked|reacted to)\s+(.*)` (was `(?: likes|liked|reacted to)…` with a
  stray leading space in one alternative).

### `Services/Parsers /LinkedInParser.swift` — expanded

* New `parseArchive(_:)` reads `Profile.csv`, `Positions.csv`, `Education.csv`,
  `Skills.csv` and `Honors.csv` and builds a rich context string
  (headline, industry, profile summary, up to 8 `Title at Company` roles,
  up to 4 `Degree, School` entries, up to 25 skills, honors count). This is the
  human‑readable equivalent of the objective cues the original's
  `LinkedInDataUpload.jsx` harvested for its narcissism/intelligence models.
* `parseProfile(_:)` (the direct‑`Profile.csv` path) is kept and now delegates to
  `parseArchive`.
* CSV parsing replaced with a proper state‑machine that handles quoted fields
  containing commas/newlines and LinkedIn's stray tab padding.

### `Models/AppState.swift`

* **`Platform`** gained a `.twitter` case (title, description, download hint,
  icon) so Twitter/X has a real upload slot again. `PlatformCard` /
  `Platform.allCases` render it automatically; the `scan` switch handles it.
* **`combinedSummary(limit:)`** rewritten:
  * default cap raised 80 → 100 (posts 30, tweets/likes 60);
  * each source is **frequency‑ranked** — most‑repeated items first, annotated
    `×N` — so the strongest interest signals survive the per‑source cap the way
    the original's duplicate‑retrieval favoured them;
  * every source is labelled with a plain‑English description and its total
    count (e.g. *"Facebook ad‑interest categories (what Meta thinks you want)
    [42 total, most frequent first]: …"*);
  * off‑Facebook activity and the richer LinkedIn string are included.

### `Views/Upload/UploadedView.swift`

* New `.twitter` scan branch — reads every `tweets*.js` and `like*.js` entry in
  the archive (handles multi‑part exports) into `twitterTweets` / `twitterLikes`.
* `.linkedin` branch now collects the five CSVs and calls `parseArchive`.
* `.google` branch surfaces a clear message when the export contains no JSON
  activity files (i.e. the participant chose HTML in Takeout).
* The opportunistic Twitter pickup is retained for the other four platforms.

### `Services/Models/PersonaEngine.swift`

* `Personality` prompt: re‑added *Motorcycle Buyers*, *Parents with Children –
  Babies/Infants*, *Parents with Children – Children/Adolescence*; labelled the
  yes/no list "data‑broker audience segments" as in the original.
* `Economic Categories` prompt: restored the detailed Employment‑Status option
  list (private company / private school / government / self‑employed + company
  size / works outside home).
* `Religion` prompt: re‑added *Mennonite*.
* `Purchasing Behaviour` prompt: restored "in order of likelihood" on sections 8
  and 9.
* Generation loop now uses a **fresh `LanguageModelSession` per category** and
  wraps each call in `do/catch` so one failed category degrades to a placeholder
  line instead of aborting the profile.

### Tests

* `DigitalReplicaVisionTests/ParserParityTests.swift` — new. Covers the YouTube
  header regression, search noise filtering, Maps prefix normalisation, the
  Twitter JS wrapper, Facebook like‑target extraction, LinkedIn multi‑CSV
  parsing, and `combinedSummary` frequency ranking.

---

## 4. Is `combinedSummary()` rich enough vs. FAISS?

**Original:** for each prediction, `llama_predictions` embedded every Google
entry with a sentence‑transformer, built an in‑memory FAISS `IndexFlatL2`, and
retrieved the `k_segments = 100` nearest entries to a per‑category query string
(e.g. *"Tell me my work‑related tasks"*). Duplicates were kept on purpose.
So Llama saw ~100 *query‑relevant* Google entries per category.

**visionOS:** no embeddings, no vector store. `combinedSummary()` now:

* frequency‑ranks each source (the cheap, on‑device proxy for "this interest
  matters more" that FAISS got from retrieving duplicates);
* includes up to 100 distinct items per source (≈ FAISS's `k`), plus a
  `(+N more)` tail count;
* labels each block and its total so the model knows the scale of the evidence;
* is built **once** and reused for all 11 prompts (the prompt itself scopes what
  the model should extract).

This is a reasonable and defensible substitute. Two honest caveats for the
write‑up:

1. **No semantic scoping.** Every category prompt sees the same summary, so the
   model does its own "retrieval" implicitly. With a very large export the
   per‑source cap can still crowd out a niche‑but‑relevant entry that FAISS would
   have surfaced for a specific query.
2. **More sources.** The original's 11‑category profile is Google‑only; the
   visionOS profile also folds in Facebook, Instagram, Twitter and LinkedIn.
   Expect the visionOS profiles to be broader. If exact comparability with the
   original's methodology matters for a given analysis, generate a Google‑only
   run by loading only the Google export.

---

## 5. Recommendations for further improvement

**High value**

1. **"Data Insights" screen (before the AI profile).** A read‑only screen
   showing the top‑20 most‑frequent searches / videos / places / topics /
   ad‑interests and the list of off‑Facebook companies — the original's
   "General Insights". The frequency data already exists inside
   `combinedSummary`; surfacing it as its own screen would restore a step of the
   original UX and strengthens the "here is what the algorithm sees" framing the
   study depends on. New screen, so flagged rather than built.
2. **Per‑category context scoping.** Cheap approximation of FAISS: keyword‑filter
   `combinedSummary` per category (e.g. Location category → prefer Maps entries;
   Employment → prefer LinkedIn + work‑related searches) before substitution.
   Keeps prompts shorter and sharper on large exports.
3. **Context‑budget guard.** Measure the summary length and, if it is large,
   reduce the per‑source cap dynamically so long exports don't silently truncate
   inside `LanguageModelSession`.

**Medium**

4. **Personality Predictions parity.** If Big‑Five / narcissism / emotion
   numbers matter to the research, either (a) bundle the original trained models
   and run them with Core ML, or (b) add an explicitly‑labelled "LLM estimate"
   version via a dedicated prompt — and document that it is not the same
   instrument as the original.
5. **Non‑English Takeout.** Match Google activity files by folder path
   (`My Activity/YouTube/…`) as well as by the localised filename, so
   non‑English exports still parse.
6. **Facebook multi‑part files.** `likes_and_reactions_2.json`,
   `your_posts…_2.json` etc. — switch those `firstMatch` calls to `allMatches`
   and concatenate (already done for Twitter and LinkedIn here).

**Low**

7. Optional PDF/text export of the generated profile for the participant to take
   away (if the ethics protocol allows it).
8. `parseOffMeta` could also keep the first event `type` (Python does) if that
   distinction is ever wanted in the summary.

---

## 6. Build status

`xcodebuild -scheme DigitalReplicaVision -sdk xrsimulator26.5` — **BUILD
SUCCEEDED**, no warnings. Target: visionOS (visionOS 26 / "2.6") simulator.

`xcodebuild test` on the visionOS 26.5 simulator — **9/9 parity tests pass**
(`ParserParityTests`) plus the pre‑existing placeholder test.
