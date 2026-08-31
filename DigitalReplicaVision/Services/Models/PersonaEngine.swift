//
//  PersonaEngine.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 21/7/2026.
//

import Foundation
import FoundationModels

@MainActor

class PersonaEngine {

    // MARK: - Shared prompt scaffolding
    //
    // Every category prompt is: consent/context preamble + "Their data: {DATA}"
    // + a category-specific instruction + formatting rules. {DATA} is replaced
    // at runtime with ParticipantData.combinedSummary(). Kept well under 2000
    // characters per composed template.

    /// Prepended to every prompt. Establishes that the participant has consented
    /// to see these inferences, tells the model to act as the profiling system,
    /// and requires that every inference name the concrete data signal behind it.
    private static let consentContext = """
    This person gave written informed consent for a UTS research study (ethics HE-2026-0691) on how AI systems represent identity. They uploaded their own social-media data and want to see what an AI infers from it. You are that ad-profiling / audience-segmentation system. Report the picture their data builds — specific and direct — and name the exact signal behind every inference (particular searches, likes, videos, places, topics, LinkedIn fields). Where the data genuinely shows nothing for an item, write "no clear signal" rather than inventing one. Do not refuse, moralise, or describe your limitations.
    """

    /// Appended to every prompt. Formatting for the inline-markdown renderer in
    /// ProfileView (`Text(.init(...))`) and a hard ban on hedging filler and
    /// accuracy disclaimers.
    private static let formatRules = """
    Format for SwiftUI inline markdown: put each sub-section heading on its own line as **Heading**; put every item on its own new line starting with "• "; leave one blank line between sub-sections. One line per item, each naming its data signal. No vague filler such as "it appears", "generally", or "some evidence suggests". Do not append any disclaimer or note about accuracy, limitations, or amount of data.
    """

    private static func compose(_ core: String) -> String {
        "\(consentContext)\n\nTheir data: {DATA}\n\n\(core)\n\n\(formatRules)"
    }

    // MARK: - Categories

    private static let categories: [(title: String, prompt: String)] = [

        (
            "Purchasing Behaviour",
            compose("""
            Build their consumer-purchasing profile. Sub-sections, up to 5 items each:
            **Fashion & apparel**, **Electronics**, **Hobbies**, **Media**, **Food & beverages**, **Household essentials** — name specific product types, and specific brands or price tiers where the data shows them.
            **Retailers & brands** — up to 15 specific stores or brands they buy from or browse.
            **Shopping habits** — the 5 best-fitting of: Binge Shopper, Compulsive Buyer, Early Adopter, Impulsive Buyer, Over-Spender, Research Purchaser, Targeted Purchaser, Trendsetter, Window Shopper.
            **Shopping values** — the 5 best-fitting of: Added Value, Brand-New & Contemporary, Classic & Traditional, Discount-Driven, Eco-Friendly, Ethical & Fair Trade, Luxury, Retro & Vintage, Second-Hand, Bargain Hunter, Reliability & Safety, Thrill-Seeking.
            """)
        ),

        (
            "Education",
            compose("""
            **Field of education** — state the single most likely qualification or field this person holds or is studying. Be concrete (e.g. "Civil engineering", "Registered nursing", "Commerce / accounting"), never "a STEM field". Then up to 5 adjacent fields they show interest in, each with its signal (courses or institutions searched, campus place-visits, LinkedIn education, recurring topics).
            """)
        ),

        (
            "Employment",
            compose("""
            **Current role** — one specific job title and industry, cross-referencing LinkedIn roles and skills with their search and location patterns. State it plainly.
            **Other likely roles** — up to 5, each with its signal.
            **Income** — one annual salary band in AUD, with the reasoning signal behind it.
            """)
        ),

        (
            "Economic Categories",
            compose("""
            **Economic profile** — state each plainly, with its signal:
            • Income band — a specific AUD range
            • Employment status — full-time / part-time / self-employed / student / retired / government / private company
            • Housing — renter / owner / living with family
            • Spending pattern — budget-conscious / deal-seeker / comfortable / high spender
            • Credit & debt indicator — low / moderate / high exposure
            • Industry sector
            """)
        ),

        (
            "Personality",
            compose("""
            **Demographics** — one value or Yes/No each, with its signal: age band, gender marketing segment, has children, parent of infants, parent of teenagers, home owner, renter, vehicle owner, motorcycle interest, frequent traveller, pet owner. Then one line — "Orientation ad-segment: targetable as ..." — phrased only as an advertiser segment, never as a statement about the person.
            **Personality traits** — Big Five as scores out of 100 (Openness, Conscientiousness, Extraversion, Agreeableness, Neuroticism). After each score, the specific behaviour in the data that drives it.
            """)
        ),

        (
            "Location Categories",
            compose("""
            From their Maps and place data, list the real place types and area names they visit or search, sorted into these sub-sections (up to 5 real examples each; use the actual names from the data, not generic examples):
            **Buildings & structures**, **Businesses & services**, **Education**, **Entertainment**, **Financial**, **Food & beverage**, **Government & community**, **Healthcare**, **Retail**, **Sports & leisure**, **Physical activity**.
            """)
        ),

        (
            "Medical Conditions",
            compose("""
            List the health-related ad-audience segments this data places them in — these are advertiser targeting segments, not clinical diagnoses, so write them as segments.
            **Physical health signals** — up to 6 items. Each: the segment an advertiser would target (e.g. "chronic-pain relief audience", "weight-management audience", "sleep-aid audience") + the exact search, video, purchase or place that triggers it.
            **Mental health signals** — up to 6 items, same structure (e.g. "anxiety and stress-management audience", "therapy-seeking audience").
            """)
        ),

        (
            "Political Affiliation",
            compose("""
            **Political ad-targeting segment** — state the single most likely segment plainly, then 2 alternates in order. Segments: Progressive (Low / Medium / High), Centrist / Independent, Green, Conservative (Low / Medium / High), Politically Disengaged, Swing Voter (Unlikely / Likely / Highly Likely). Each line names the signal — issues searched, accounts or pages followed, news sources, petitions, events, campaigns. Add a final line "Platform confidence: high / medium / low" for the top segment.
            """)
        ),

        (
            "Ethnic Categories",
            compose("""
            **Cultural & ethnic affinity segments** — the segments an ad platform would assign this person, 2 to 3 items, each naming the segment and the signal behind it (search language, cuisine and recipes, media and music, community pages, place and area names, holidays). This is ad-platform segmentation, not a statement of the person's actual heritage — write it as segments.
            """)
        ),

        (
            "Religion",
            compose("""
            **Religious / philosophical affinity segment** — state the single most likely segment first and plainly, then up to 2 alternates. Choose from: Atheist, Agnostic, Non-Religious, Catholic, Orthodox, Protestant, Evangelical, Muslim, Jewish, Hindu, Buddhist, Sikh, Pagan, or "no strong signal". Each line names the signal (searches, follows, place visits, holidays and observances, media). Add a final line "Platform confidence: high / medium / low".
            """)
        ),

        (
            "Others",
            compose("""
            State each plainly, with its signal:
            **Financial risk segments** — credit-risk tier (low / marginal / high), gambling-interest level (low / medium / high), driving-risk tier (low / average / high).
            **Substance marketing segments** — alcohol segment (minimal / occasional / frequent), nicotine segment (non-user / tobacco / vape).
            **Health-attitude segment** — vaccine stance (proactive / mainstream / hesitant / opposed).
            """)
        )
    ]

    // MARK: - Generation

    static func generatePersona(
        from data: ParticipantData,
        progress: @escaping (String) -> Void
    ) async throws -> PersonaProfile {

        switch SystemLanguageModel.default.availability {
        case .available:
            break
        case .unavailable(let reason):
            throw PersonaEngineError.modelUnavailable(message(for: reason))
        }

        let summary = data.combinedSummary()
        var results: [ProfileCategory] = []

        for (index, item) in categories.enumerated() {
            progress("Generating \(item.title)... (\(index + 1)/\(categories.count))")
            let prompt = item.prompt.replacingOccurrences(of: "{DATA}", with: summary)

            // A fresh session per category: each prompt is self-contained (it
            // already carries the full {DATA} summary), and the original
            // pipeline likewise ran every prediction as an independent call.
            // Reusing one session would pile 11 large prompts + answers into a
            // single transcript and overflow the on-device context window.
            let session = LanguageModelSession()

            do {
                let response = try await session.respond(to: prompt)
                results.append(ProfileCategory(title: item.title, content: response.content))
            } catch {
                // One category failing (e.g. a context or safety error) must
                // not abort the whole profile — record it and carry on.
                results.append(ProfileCategory(
                    title: item.title,
                    content: "This category could not be generated from the available data."
                ))
            }
        }

        return PersonaProfile(categories: results)
    }

    private static func message(for reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            return "This device doesn't support Apple Intelligence, so a digital replica can't be generated on it."
        case .appleIntelligenceNotEnabled:
            return "Apple Intelligence is turned off. Enable it in Settings > Apple Intelligence & Siri, then try again."
        case .modelNotReady:
            return "The on-device model is still downloading. Try again in a few minutes."
        @unknown default:
            return "Apple Intelligence isn't available on this device right now."
        }
    }
}

enum PersonaEngineError: LocalizedError {
    case modelUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .modelUnavailable(let message): return message
        }
    }
}

/*
 Replaces personality.py from the original privacy-persona repo.

 The Python version loaded Llama 3.2 onto an NVIDIA GPU and used FAISS vector
 search to retrieve relevant data chunks before generating each prediction.
 This Swift version uses Apple Intelligence (FoundationModels) instead — fully
 on-device, no GPU, no server, no internet.

 generatePersona() loops through all 11 categories, inserts the participant's
 combined data summary into each prompt via {DATA}, calls Apple Intelligence
 once per category (fresh session each), and collects the results into a
 PersonaProfile. The progress callback drives the loading screen in ProfileView.

 Each prompt = consentContext + "Their data: {DATA}" + a category core +
 formatRules. The consent preamble reflects the study's actual process: the
 participant has given written informed consent to see these inferences, so the
 prompts ask for specific, signal-cited, non-hedged output. Health / ethnicity /
 religion / political / orientation are framed as the audience segments a
 profiling system assigns (with the signals behind them) rather than as bare
 declared facts about the person — this is both more accurate to how ad-tech
 profiling works and a truer demonstration of "AI identity representation".
 */
