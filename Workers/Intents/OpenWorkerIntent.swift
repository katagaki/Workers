import AppIntents
import CloudflareKit

struct OpenWorkerIntent: OpenIntent {
    static let title: LocalizedStringResource = "Intents.OpenWorker.Title"
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Intents.Worker.Type")
    var target: WorkerEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        try await ResourceLinkRouter.open(worker: target)
        return .result()
    }
}
