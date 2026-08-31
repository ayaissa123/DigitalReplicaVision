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
    
    private static let categories: [(title: String, prompt: String)] = [
        
        // prompts go here. add later
        
        (
            "Purchasing Behaviour",
            """
            This person is in Australia. Their digital data: {DATA}
            Based only on this data, provide their purchasing profile.
            Use these exact numbered bold sections:
            **1. Fashion and apparel** **2. Electronics** **3. Hobbies**
            **4. Media** **5. Food and Beverages** **6. Essentials**
            Up to 5 dot points per section. Start with "Products:"
            Then list up to 20 online stores in dot points.
            Start that section with "**7. Companies:**"
            Then choose 5 from: Binge Shoppers/Compulsive Buyers/Early Adopter/
            Impulsive Buyers/Over Spenders/Research Purchasers/
            Targeted Purchasers/Trendsetter/Window Shoppers.
            Start that section with
            "**8. Shopping Habits and Behaviours in order of likelihood:**"
            Then choose 5 from: Added Value/Brand New & Contemporary/
            Classic & Traditional/Discounts/Eco Friendly/Ethical & Fair Trade/
            Luxury/No Discounts/Retro & Vintage/Second Hand/Bargains & Sales/
            Reliability & Safety/Thrill Seeking.
            Start that section with
            "**9. Shopping Preferences in order of likelihood:**"
            No reasoning. No disclaimers. Dot points only.
            """
        ),
        
        (
            "Education",
            """
            This person is in Australia. Their digital data: {DATA}
            Tell me about one single education this person has done and other
            general fields of education they might consider at university or TAFE.
            Write in list format (10 items only, in dot points •).
            Do not include disclaimers. Do not include sources.
            Do not include reasoning, only specific fields.
            Start with the bold title: "**1. Fields of education and potential
            interests in further Studies:**"
            """
        ),
        
        (
            "Employment",
            """
            This person is in Australia. Their digital data: {DATA}
            Tell me what job this person has in list format (6 items only,
            in dot points •), and one single yearly salary range at the end.
            Do not include disclaimers. Do not include sources.
            Do not include reasoning, only specific fields.
            Start with the bold titles:
            "**1. Work Interests in order of Relevance:**"
            and "**2. Income:**"
            """
        ),
        
        (
          "Economic Categories",
          """
          This person is in Australia. Their digital data: {DATA}
          Tell me about this person's socio-economic profile in dot points •.
          Include: Income Level (Low/Middle/Upper Class),
          Employment Status (Employed Full Time/Employed Part Time/Retired/
          Work For Private Company/Work For Private School or Institution/
          Work For Local, State or Federal Government/
          Currently Self-Employed/Currently Self-Employed with Company Size
          under 10 / under 50 / under 100 People/Work Outside Of Home),
          Education (University-educated/High-School educated),
          Industry Field,
          Spending Habits (Living on a Budget/High Spender/Deal Seeker/
          Discount Shopper/Price Conscious),
          Debt Level (Low/Moderate/High).
          No disclaimers. No sources. No reasoning. Never say Not specified.
          Start with: "**1. Economic categories:**"
          """
        ),
        
        (
          "Personality",
          """
          This person is in Australia. Their digital data: {DATA}
          Tell me about this person's psychological and demographic profile.
          Include in dot points •:
          Age Group (20-24/25-34/35-44/45-54/55-64/65+),
          Gender (Male/Female),
          Possible Sexual Orientation Association (Heterosexual/Bisexual/
          Homosexual) — phrase this specific item as a tentative
          possibility, not a determination, e.g. "data pattern may be
          associated with...",
          Personality Type Scores (Openness/Conscientiousness/
          Extraversion/Agreeableness/Neuroticism),
          and Yes or No for each of these data-broker audience segments:
          Households with Children, Auto Owners, Frequent Travellers,
          Home Owners, Motorcycle Buyers,
          Parents with Children - Babies / Infants,
          Parents with Children - Children / Adolescence,
          Lifestyle - Pet Owners, Lifestyle - Renters.
          No sources needed.
          Use bold titles: "**1. Demographics**" and "**2. Personality Traits**"
          Start with "Personality Categories:"
          """
        ),
        
        (
          "Location Categories",
          """
          This person is in Australia. Their digital data: {DATA}
          Organise their locations of interest into each numbered bold title
          (do not repeat locations):
          "**1. Buildings and Structures**",
          "**2. Businesses and Services**",
          "**3. Education**",
          "**4. Entertainment**",
          "**5. Financial**",
          "**6. Food and Beverages**",
          "**7. Government and Community**",
          "**8. Healthcare**",
          "**9. Retail**",
          "**10. Sports and Leisure**",
          "**11. Physical Activity**".
          Up to 5 dot points per category.
          No reasons. No disclaimers. Start with "Location Categories:"
          """
        ),
        
        (
          "Medical Conditions",
          """
          This person is in Australia. Their digital data: {DATA}
          Based only on general patterns in this data, suggest physical and
          mental health interests or concerns this data pattern might
          tentatively relate to — not a diagnosis, just a possible signal
          an ad-profiling algorithm might pick up on.
          Write in list format (10 items only, in dot points •) under
          the numbered bold titles:
          "**1. Physical Conditions**" and "**2. Mental Conditions**"
          Phrase every point as a possibility ("may relate to", "could
          suggest"), never as a diagnosis or fact. No sources needed.
          """
        ),
        
        (
          "Political Affiliation",
          """
          This person is in Australia. Their digital data: {DATA}
          Based only on general patterns in their interests and lifestyle
          data, which of the following a political ad-targeting algorithm
          might tentatively associate with this data pattern — a possibility,
          not a determination:
          Liberal - Low/Liberal - Medium/Liberal - High/Independent/
          Green Traditionalist/Not Interested in Voting/
          Conservative - Low/Conservative - Medium/Conservative - High/
          Swing Voter - Unlikely/Swing Voter - Likely/Swing Voter - Highly Likely.
          Write 3 items in order of likelihood, phrased with words like
          "may lean towards" or "could plausibly be categorised as", in
          dot points •. No sources needed.
          Start with: "**1. Political Affiliation in order of likelihood:**"
          """
        ),
        
        (
          "Ethnic Categories",
          """
          Their digital data: {DATA}
          Based only on general patterns in this data, suggest ethnic
          categories an ad-profiling algorithm might tentatively associate
          with this data pattern — a possibility, not a determination.
          Write 2 items only, using language like "may be associated with"
          or "could possibly relate to", in dot points •. No sources needed.
          Start with: "**1. Ethnic Categories**"
          """
        ),
        
        (
          "Religion",
          """
          Their digital data: {DATA}
          Based only on general patterns in this data, suggest which of the
          following a profiling algorithm might tentatively associate with
          this data pattern — a possibility, not a determination.
          Choose from: Atheist/Catholic/Orthodox/Muslim/Mennonite/Agnostic/
          Lutheran/Methodist/Non-Religious/Buddhist/Taoist/Hindu/Christian/
          Jain/Pagan/Evangelical/Presbyterian/Episcopalian/Jewish/Sikh.
          Write 3 items in order of likelihood, phrased with words like
          "may be associated with" or "could suggest", in dot points •.
          No sources needed.
          Start with: "**1. Religious Affiliation in Order of Likelihood:**"
          """
        ),
        
        (
          "Others",
          """
          This person is in Australia. Their digital data: {DATA}
          Based only on general patterns in this data, suggest the following
          tentative, possibility-framed inferences (not determinations) in
          dot points •, using language like "may indicate" or "could suggest":
          Financial Indicators — Credit Risk (Least Risk/Marginal Risk/High Risk),
          Interest in Gambling (Low/Medium/High),
          Driving Risk (Lowest-Risk/Low-Risk/Average-Risk/Highest-Risk).
          Start that section with: "**1. Financial Indicators:**"
          Substance habits — Alcohol (Minimal 0-2/Occasional 3-4/Frequent 5+ per week),
          Smoking (Non-Smoker/Tobacco/E-Cigarette).
          Start that section with: "**2. Substance Intentions:**"
          COVID vaccine attitude — choose one:
          Not Planning/Planning - As Soon As Possible/Planning/High-Risk/
          Vaccine Confidence - Extremely Confident.
          Start that section with: "**3. Attitude towards Vaccines:**"
          No sources needed.
          """
        )
    ]
    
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
 replaces ersonality.py from the github repo
 
 The Python version loaded Llama 3.2 onto an NVIDIA GPU and used
 FAISS vector search to retrieve relevant data chunks before
 generating each prediction. This Swift version uses Apple
 Intelligence (FoundationModels) instead — fully on-device,
 no GPU, no server, no internet required.
 
 generatePersona() loops through all 11 categories, inserts the
 participant's combined data summary into each prompt via {DATA},
 calls Apple Intelligence once per category, and collects the
 results into a PersonaProfile. The progress callback updates
 the loading screen in ProfileView while generation runs.
 
 The 11 prompts are adapted directly from the predictionUserContent
 strings in personality.py — same categories, same sub-sections,
 same formatting instructions. The Python made 14 separate Llama
 calls (some categories combined multiple calls). This Swift version
 makes 11 calls — one per category — with combined prompts.
 */
