import CloudflareKit
import SwiftUI

struct WorkerBuildTriggerRow: View {
    let trigger: WorkerBuildTrigger

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(trigger.triggerName)
                .font(.headline)
            if let connection = trigger.repoConnection {
                Label(connection.fullName, systemImage: "chevron.left.forwardslash.chevron.right")
                    .labelStyle(.compact)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if !trigger.branchIncludes.isEmpty {
                Label(trigger.branchIncludes.joined(separator: ", "), systemImage: "arrow.triangle.branch")
                    .labelStyle(.compact)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if !trigger.buildCommand.isEmpty {
                LabeledContent(.workersBuildsBuildCommand, value: trigger.buildCommand)
                    .font(.footnote)
            }
            if !trigger.deployCommand.isEmpty {
                LabeledContent(.workersBuildsDeployCommand, value: trigger.deployCommand)
                    .font(.footnote)
            }
            LabeledContent(.workersBuildsRootDirectory, value: trigger.rootDirectory)
                .font(.footnote)
            if let cachingEnabled = trigger.buildCachingEnabled {
                LabeledContent(
                    .workersBuildsBuildCaching,
                    value: cachingEnabled
                        ? String(localized: .workersDetailEnabled)
                        : String(localized: .workersDetailDisabled)
                )
                .font(.footnote)
            }
        }
        .padding(.vertical, 2)
    }
}
