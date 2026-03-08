import Foundation

enum ReferenceFocusPresetStore {
    static func load(from userDefaults: UserDefaults = .standard) -> [ReferenceFocusPreset] {
        guard let data = userDefaults.data(forKey: SettingsStorageKey.savedReferenceFocusPresets.rawValue) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ReferenceFocusPreset].self, from: data)) ?? []
    }

    static func save(
        _ presets: [ReferenceFocusPreset],
        to userDefaults: UserDefaults = .standard
    ) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(presets) else { return }
        userDefaults.set(data, forKey: SettingsStorageKey.savedReferenceFocusPresets.rawValue)
    }

    static func upsert(
        name: String,
        query: String,
        references: [ReferenceFocusPreset.ReferenceBinding],
        createdAt: Date = Date(),
        into userDefaults: UserDefaults = .standard
    ) -> [ReferenceFocusPreset] {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            return load(from: userDefaults)
        }

        let preset = ReferenceFocusPreset(
            name: trimmedName,
            query: query,
            references: references,
            createdAt: createdAt
        )
        var presets = load(from: userDefaults).filter {
            $0.name.caseInsensitiveCompare(trimmedName) != .orderedSame
        }
        presets.insert(preset, at: 0)
        if presets.count > 8 {
            presets = Array(presets.prefix(8))
        }
        save(presets, to: userDefaults)
        return presets
    }
}
