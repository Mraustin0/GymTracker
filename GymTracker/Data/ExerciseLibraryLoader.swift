import Foundation
import SwiftData

/// First-launch enrichment: for every seeded exercise, hit exercisedb.dev's
/// free search endpoint, pick a result whose name hints at the right equipment,
/// stash the gifUrl on `Exercise.imageURL`. `ExerciseHistoryView` renders it
/// — nothing else does, so thumbnails stay on SF Symbols everywhere.
///
/// Dataset: https://oss.exercisedb.dev (free, no key, open source mirror).
enum ExerciseLibraryLoader {
    // Bumped to v2 — forces a re-fetch so any stale yuhonas URLs saved by
    // older builds get replaced with exercisedb.dev gifs.
    private static let enrichedKey = "exercises_enriched_exercisedb_v2"
    private static let searchBase = URL(string: "https://oss.exercisedb.dev/api/v1/exercises/search")!

    @MainActor
    static func enrichIfNeeded(into context: ModelContext) async {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: enrichedKey) else { return }

        let library = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        // Every exercise is a target — overwrite stale legacy URLs too.
        let targets = library
        guard !targets.isEmpty else {
            defaults.set(true, forKey: enrichedKey)
            return
        }

        let specs = targets.map { Spec(id: $0.persistentModelID, name: $0.name, equipment: $0.equipment) }

        let urlByID = await withTaskGroup(of: (PersistentIdentifier, String?).self) { group in
            for spec in specs {
                group.addTask { (spec.id, await lookup(name: spec.name, equipment: spec.equipment)) }
            }
            var acc: [PersistentIdentifier: String] = [:]
            for await (id, url) in group {
                if let url { acc[id] = url }
            }
            return acc
        }

        for exercise in targets {
            if let url = urlByID[exercise.persistentModelID] {
                exercise.imageURL = url
            }
        }
        try? context.save()
        defaults.set(true, forKey: enrichedKey)
    }

    private struct Spec: Sendable {
        let id: PersistentIdentifier
        let name: String
        let equipment: String
    }

    private struct SearchResponse: Decodable {
        let data: [SearchResult]
    }

    private struct SearchResult: Decodable {
        let name: String
        let gifUrl: String
    }

    private static func lookup(name: String, equipment: String) async -> String? {
        var components = URLComponents(url: searchBase, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "search", value: normalize(name)),
            URLQueryItem(name: "limit", value: "8"),
        ]
        guard let url = components.url else { return nil }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let response = try JSONDecoder().decode(SearchResponse.self, from: data)
            return pickMatch(results: response.data, equipment: equipment)
        } catch {
            return nil
        }
    }

    /// Our seed uses abbreviations ("DB Press", "BB Row"); the API spells
    /// them out. Expand before searching.
    private static func normalize(_ name: String) -> String {
        var normalized = " " + name.lowercased() + " "
        let substitutions: [(String, String)] = [
            (" db ", " dumbbell "),
            (" bb ", " barbell "),
            (" ez ", " ez barbell "),
            ("-", " "),
        ]
        for (from, to) in substitutions {
            normalized = normalized.replacingOccurrences(of: from, with: to)
        }
        return normalized.trimmingCharacters(in: .whitespaces)
    }

    private static func pickMatch(results: [SearchResult], equipment: String) -> String? {
        guard !results.isEmpty else { return nil }
        let keyword = equipmentKeyword(for: equipment)
        if !keyword.isEmpty,
           let match = results.first(where: { $0.name.lowercased().contains(keyword) }) {
            return match.gifUrl
        }
        return results.first?.gifUrl
    }

    private static func equipmentKeyword(for equipment: String) -> String {
        switch equipment {
        case "Barbell": "barbell"
        case "Dumbbell": "dumbbell"
        case "EZ Bar": "ez"
        case "Cable": "cable"
        case "Machine": "machine"
        case "Bodyweight": "body weight"
        default: equipment.lowercased()
        }
    }
}
