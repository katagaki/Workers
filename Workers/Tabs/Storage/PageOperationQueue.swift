import Foundation

@MainActor
final class PageOperationQueue {
    private var activeTask: Task<Void, Never>?

    func run(_ operation: @escaping @MainActor () async -> Void) async {
        guard !Task.isCancelled else { return }
        let previousTask = activeTask
        let currentTask = Task { @MainActor in
            await previousTask?.value
            guard !Task.isCancelled else { return }
            await operation()
        }
        activeTask = currentTask
        await withTaskCancellationHandler {
            await currentTask.value
        } onCancel: {
            currentTask.cancel()
        }
        if activeTask == currentTask {
            activeTask = nil
        }
    }
}
