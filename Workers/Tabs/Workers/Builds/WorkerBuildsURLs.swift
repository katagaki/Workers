import Foundation

enum WorkerBuildsURLs {
    static let githubAppInstallURL = URL(string: "https://github.com/apps/cloudflare-workers-and-pages/installations/new")!

    static func dashboardBuildsURL(accountId: String, scriptName: String) -> URL {
        URL(string: "https://dash.cloudflare.com/\(accountId)/workers/services/view/\(scriptName)/production/settings/builds")!
    }
}
