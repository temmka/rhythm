import Foundation

enum SharedStorage {
    static let defaultAppGroupId = "group.com.temmka.rhythm"
    static let fileName = "rhythm_data.json"

    static func candidateAppGroupIds() -> [String] {
        var ids: [String] = []
        if let plistId = Bundle.main.object(forInfoDictionaryKey: "RhythmAppGroup") as? String,
           !plistId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ids.append(plistId)
        }
        if let bundleId = Bundle.main.bundleIdentifier, !bundleId.isEmpty {
            let baseId = bundleId.hasSuffix(".widgets")
                ? String(bundleId.dropLast(".widgets".count))
                : bundleId
            ids.append("group.\(baseId)")
        }
        ids.append(defaultAppGroupId)

        var unique: [String] = []
        for id in ids where !unique.contains(id) {
            unique.append(id)
        }
        return unique
    }

    static func resolvedContainerURL() -> URL? {
        let fm = FileManager.default
        for groupId in candidateAppGroupIds() {
            if let url = fm.containerURL(forSecurityApplicationGroupIdentifier: groupId) {
                return url
            }
        }
        return nil
    }

    static func legacyDocumentsFileURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent(fileName)
    }

    static func dataFileURL() -> URL {
        let fm = FileManager.default
        let legacyURL = legacyDocumentsFileURL()

        if let containerURL = resolvedContainerURL() {
            let sharedURL = containerURL.appendingPathComponent(fileName)
            if !fm.fileExists(atPath: sharedURL.path) && fm.fileExists(atPath: legacyURL.path) {
                try? fm.copyItem(at: legacyURL, to: sharedURL)
            }
            return sharedURL
        }

        return legacyURL
    }

    static func load() -> PlannerData {
        let url = dataFileURL()
        guard FileManager.default.fileExists(atPath: url.path) else {
            return PlannerData()
        }
        do {
            let raw = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(PlannerData.self, from: raw)
        } catch {
            return PlannerData()
        }
    }

    static func save(_ data: PlannerData) {
        let url = dataFileURL()
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let encoded = try encoder.encode(data)
            try encoded.write(to: url, options: [.atomic])
        } catch {
            // Silently ignore write failures in non-critical context
        }
    }

    @discardableResult
    static func toggleCompletion(taskId: UUID, on date: Date = Date()) -> PlannerData {
        var data = load()
        let key = DateKey.string(from: date)
        var set = data.completions[key] ?? []
        if set.contains(taskId) {
            set.remove(taskId)
        } else {
            set.insert(taskId)
        }
        data.completions[key] = set
        save(data)
        return data
    }
}
