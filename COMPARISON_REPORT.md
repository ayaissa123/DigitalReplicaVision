# Digital Replica vs privacy-persona

Study: UTS HE-2026-0691. Audit and changes: 6 September 2026.

## Scope and provenance

Changes were made in `/Users/ayaissa/Desktop/App`, preserving its current UI and immersive implementation. `App.zip` is an older snapshot: 10 of its 20 Swift/Markdown source files differ from the starting folder. The current folder already included an earlier report and some parity fixes; this report supersedes its unverified claims.

Cloning `https://github.com/digital-replica/privacy-persona` failed with authentication errors, including with the credential helper disabled. Therefore this comparison uses the supplied `privacy-persona-main` folder: all 46 Python/JavaScript/JSX/Markdown files in its ZIP matched that folder. **The current GitHub HEAD was not verified.** Main references: all parser modules, `personality.py`, `llama_predictions.py`, backend routes/model code, React upload/display/prediction components, README, and the repository's developer and data-download PDFs. The assessment PDF provides study context, not authority to change the requested scope.

## What matched

All five platform integrations already existed in the current folder. Google combines three Python parsers, making seven platform parser modules in Python versus five main Swift parser files. Twitter already had an upload slot. All 11 profile titles matched, in order:

Purchasing Behaviour; Education; Employment; Economic Categories; Personality; Location Categories; Medical Conditions; Political Affiliation; Ethnic Categories; Religion; Others.

Existing matches included Search noise filtering, Maps title normalization, positive Facebook reaction selection (`LIKE`, `HAHA`, `WOW`, `LOVE`), Facebook first-post extraction, nested ad preferences, Instagram `Name.value`, and Twitter's distinct `full_text`/`fullText` keys. Home, uploading, category viewing and in-memory deletion were present. SwiftUI, RealityKit, FoundationModels and existing AppState properties remain. No network client or external AI service was added.

## Parser and import corrections

| Source | Discrepancy and implemented correction |
|---|---|
| Google Search | Text extraction matched, but timestamps were discarded. Added structured records alongside existing string arrays. |
| YouTube | Python does **not** require a header; Swift did. Now accepts headerless records and retains channel/timestamp. Archive routing prevents Search/Maps titles being misclassified. Both implementations exclude titles containing an HTTP(S) URL anywhere, not just bare URLs. |
| Maps | Retains `activity_type` and timestamp; preserves Python's case-sensitive notification rule. Model evidence now attaches activity type to place text so directions are not automatically described as visits. |
| Facebook | Multipart JSON files are concatenated. Keeps first off-Meta event type alongside company names. Supports named array wrappers and tolerates malformed neighbouring elements. Existing text-array interfaces remain. |
| Instagram | Skips malformed neighbouring elements individually instead of losing the whole topic array. Missing fields do not crash. |
| Twitter/X | Removed the fallback that split valid plain JSON at an equals sign inside tweet text. Handles BOM, recognized JS assignments, plain JSON, trailing semicolons, multipart files, `tweet(s)` and `like(s)` filenames. Malformed selected JS is reported. |
| LinkedIn | Fixed CRLF/CR line boundaries, BOM, escaped quotes and quoted multiline fields; rejects unclosed quotes. Added endorsements, explicit ad-targeting age/gender labels and six objective counts/flags used by the React upload component. Existing headline, summary, industry, roles, education, skills and honors context remains. |

Python LinkedIn parsing is a pass-through of a frontend-produced feature dictionary, **not a CSV parser**. Swift retains a text summary, including objective counts and attributed original age/gender values rather than Python's lossy lower-age-bound and binary-gender encodings. It is not byte-for-byte dictionary parity. Structured Google records use `text` rather than Python's `query`/`title`/`place`; their semantic fields are preserved. Swift deliberately drops empty/malformed values instead of reproducing Python exceptions or blank output records.

`ArchiveImporter` now parses into a value copy and commits only a usable result. Replacements clear missing sub-sources from the replaced platform, preserve other platforms and invalidate the previous profile. Malformed JSON, malformed Twitter JS and unusable archives report errors while retaining the old upload. Partial status shows actual counts; non-object rows are reported as skipped. Imports only extract files, ignore macOS resource-fork entries and impose a reported 256 MB limit per extracted file. Mixed-platform opportunistic Twitter pickup was removed to avoid unrelated upload slots overwriting Twitter data.

The React Google uploader applies a **one-year cutoff at local midnight** and excludes undated records. Swift now applies the same policy during archive import, with excluded counts shown. Pure parser methods remain unfiltered for direct parity tests. This changes the current folder's prior all-history behaviour and must be held constant during research runs.

## Profile generation and context

The original makes **16 Llama calls**, merged into 11 categories (four purchasing calls and three Others calls). Swift retains 11 independent category sessions. The earlier report's claim of 14 calls and exact prompt parity was incorrect.

Restored purchasing section numbering, the 20-store limit, original shopping-label vocabulary including “No Discounts,” and likelihood ordering. Education, employment, economic and location sections now more closely preserve the original organization. Explicit unknowns and evidence attribution are retained instead of forcing guesses. Big Five descriptions are tentative observations, not invented validated scores.

**Intentional sensitive-category difference:** medical conditions, ethnicity, religion, politics and sexual orientation are not inferred from behavioural proxies, including as advertising segments. Their headings remain, but prompts permit only explicit self-descriptions or attributed existing platform labels. Financial risk and substance/health claims likewise are not fabricated from interests. This is a material change from both original inference prompts and the starting app; it is not exact methodological parity. The research must describe this difference rather than claim equivalent instruments.

Previously every prompt received the same potentially enormous frequency summary. `combinedSummary()` now provides deterministic case-sensitive counts, source labels, selected metadata and category keyword ranking for purchasing, education, employment, economics and locations. It shares a default **6,000 UTF-8-byte evidence budget** among nonempty sources, with per-item caps. Long text can no longer grow the prompt without bound. This is a byte heuristic, not a token guarantee: context-limit errors retry with 3,000 and 1,500 bytes. Responses are capped at 900 tokens; refusals are not retried to circumvent model safeguards. Empty input and total generation failure no longer become a successful profile. Revision checks prevent an old profile response being committed after upload replacement or deletion.

**Not equivalent to FAISS:** the original uses Search, with YouTube fallback, for most categories and Maps/fallback for locations. It retrieves up to 100 semantic neighbours per query using MiniLM embeddings, retaining duplicates. Swift continues to combine all uploaded platforms and performs lexical/frequency selection, not semantic nearest-neighbour retrieval. Equal source budgets can suppress relevant long-tail items. Metadata richness and bounded input improve reliability but do not establish equal inference accuracy. The original also has a small-index issue: FAISS can return `-1` neighbours when fewer than 100 records exist, which Python indexes as the final entry; this artifact was not reproduced.

## Frontend parity and remaining gaps

Added the missing **General Insights** tab: top-20 exact-text frequency observations, LinkedIn export fields and off-Meta event types, available without model generation. Existing screens keep their design; upload/profile handling changed only for correctness. RealityKit scenes and scenario generation were not modified. The supplied desktop app contains no implemented immersive scenarios; its documentation proposes them as future work.

The separate Facebook/LinkedIn/Twitter trained-model prediction pipelines remain absent. These use distinct trained models and datasets, not the 11-category LLM. FoundationModels cannot reproduce their psychometric scores simply by adopting their prompts. No substitute scores or external models were added under the Apple-Intelligence-only constraint. PDF export remains absent; it is a secondary frontend gap, deferred rather than introducing a persistent participant-data copy into the current session flow.

## Validation and limits

- **29 tests passed on macOS** using the actual parser/AppState/PersonaEngine source and ZIPFoundation: 10 expected-output tests generated by executing the supplied Python parsers on synthetic records, 10 new import/context/state regression tests, 8 existing parity tests and 1 existing placeholder.
- Xcode project syntax validated with `plutil`; all 19 app Swift files are registered in the app Sources phase, including the new helpers and Insights view. ZIPFoundation is explicitly linked to the test target for archive fixtures.
- **All app Swift files typechecked successfully for `arm64-apple-xros26.5`** against the installed XROS SDK. Dependency interfaces were built from the existing ZIPFoundation and RealityKitContent source; a temporary Bundle accessor supported typechecking only. This does not validate asset compilation or packaging.
- Full `xcodebuild`/simulator execution was blocked by the environment's SwiftPM nested-sandbox error and unavailable CoreSimulator service. No full-build success or simulator test pass is claimed.
- The project remains at its existing **visionOS 26.5** deployment target. The installed FoundationModels interface declares visionOS **26.0+** availability. “visionOS 2.6” is not interchangeable with 26.x; the requested literal target cannot be validated as stated. See [Apple FoundationModels documentation](https://developer.apple.com/documentation/foundationmodels).
- No participant data was submitted to an AI service or used for model evaluation. End-to-end Apple Intelligence generation, physical headset behaviour, asset packaging and UI rendering still require Xcode/headset validation.

## Recommendations

1. Freeze the source snapshot, date window, input platforms, prompt version and device/OS model version for comparable study sessions. Use identical synthetic or appropriately authorized evaluation exports to measure differences; parser parity alone does not prove research validity.
2. Benchmark lexical evidence selection against the original FAISS retrieval before claiming equivalent context. Consider a separately documented Google-only evaluation condition.
3. Add fixtures for actual supported export versions and languages. English headers and known paths remain assumptions; not every schema variation is supported. Very large archives still need memory/responsiveness testing, and separate ZIP-volume merging is not implemented.
4. Run a complete Xcode build and headset smoke test, including model unavailable/refusal/context errors and deletion during generation. The unchanged scenario code still logs generated text snippets; review that logging before participant sessions. Deletion clears app state, not the participant's original files in Files, and cannot promise immediate memory zeroization of an in-flight model request. The existing deletion-screen wording overstates this behaviour.
5. Treat trained-model scores, optional PDF export, and the assessment's additional scenario ideas as separate scope decisions. Do not represent FoundationModels narratives as the original validated ML instruments.


# Instagram import fix

The supplied August 2026 Instagram JSON export has no legacy `your_topics.json`. Its newer topic preference file contains empty topic lists. It does contain seven keyword search records in `logged_information/recent_searches/word_or_phrase_searches.json`.

The importer now accepts these searches and retains them separately in `instagramSearches`. Profile context labels them “Instagram keyword searches”; they are not presented as algorithmic interests. Legacy topic imports remain supported. Replacement clears stale Instagram records, and failed imports retain prior data. A search-only import is marked partial because legacy topics are absent.

Validation: 37 host tests pass, including a local test loading the exact supplied ZIP and asserting seven imported searches. Swift 6 visionOS source typechecking passes. A full Xcode build and headset validation remain outstanding.

Research comparison: keyword searches extend the original Python topics-only input. They must be documented as an additional source when comparing study implementations. No messages, photos, or videos are imported by this change.


# Profile rollback

Removed the unsolicited Insights tab, its view, enum case, and Xcode references.
Restored the original ProfileView layout from the pre-change backup, preserving only the data-revision protection against stale generation results after upload or deletion.
Restored the original shared-summary, fresh-session-per-category generation flow and category failure text. Restored ordinary prediction prompts from the backup. Sensitive-trait categories and the sensitive demographic portion retain explicit-information-only handling; this is not a byte-for-byte prompt rollback.
Google and Instagram importer fixes, richer source summaries, and supermarket code remain unchanged. ResearchPrompt remains for supermarket narration.

Validation: Swift 6 visionOS source typechecking and Xcode project syntax validation pass. Host regression suite passes (37 tests). No headset or full Xcode build validation was performed.


# Prediction prompt alignment with attached privacy-persona ZIP

Reference: backend/app/services/models/llama/personality.py from the supplied ZIP, read directly locally.

Updated PersonaEngine.swift to retain the original 11 category titles and order, all 34 numbered bold subsection headings, the shopping habit/preference label sets, the online-store limit of 20, product/location limits of 5 per section, education limit of 10 and employment limit of 6. Matched the concise bullet-list style without per-item explanations. Unsupported items are not invented to fill quotas. The original medical heading spelling is retained for parity.

This is an adaptation, not verbatim equivalence. Sensitive attributes require explicit self-disclosures or attributed exported labels, not behavioural inference. Unsupported financial risk/debt and psychometric scores are not fabricated. Sensitive sections preserve attribution. Item quotas are upper bounds. One FoundationModels session per displayed category and the existing combined summary remain; the Python repo uses separate calls for some subsections and FAISS retrieval. Identical generated predictions are not expected across different models and evidence pipelines.

No UI, Insights tab, parser, or supermarket changes were made in this update.

Validation: all 34 original bold subsection headings found in the updated Swift prompts; 37 host tests pass; Swift 6 visionOS typechecking passes. Output generation has not been evaluated on the headset, and a full Xcode build was not run.
