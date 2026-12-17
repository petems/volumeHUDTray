//
//  UpdateChecker.swift
//  by Danny Stewart (2026)
//  MIT License
//  https://github.com/dannystewart/volumeHUD
//

#if !SANDBOX
    import Foundation

    enum UpdateChecker {
        private struct Release: Decodable {
            let tag_name: String
        }

        /// volumeHUD-PS is a local fork with no published releases; comparing against upstream's
        /// version numbers would offer an "update" that replaces this fork. Set to an "owner/repo"
        /// with releases to re-enable; the API request and release links are both built from it.
        static let releasesRepo: String? = nil

        static var isEnabled: Bool { releasesRepo != nil }

        static var latestReleaseURL: URL? {
            releasesRepo.flatMap { URL(string: "https://github.com/\($0)/releases/latest") }
        }

        static func isUpdateAvailable() async throws -> Bool {
            guard
                let repo = releasesRepo,
                let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else { return false }
            var request = URLRequest(url: url)
            request.setValue("application/vnd.github.v3+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let release = try JSONDecoder().decode(Release.self, from: data)
            let latest = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
            let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "4.0"
            let latestComponents = latest.split(separator: ".").compactMap { Int($0) }
            let currentComponents = current.split(separator: ".").compactMap { Int($0) }
            for index in 0 ..< max(latestComponents.count, currentComponents.count) {
                let latestPart = index < latestComponents.count ? latestComponents[index] : 0
                let currentPart = index < currentComponents.count ? currentComponents[index] : 0
                if latestPart != currentPart { return latestPart > currentPart }
            }
            return false
        }
    }
#endif // !SANDBOX
