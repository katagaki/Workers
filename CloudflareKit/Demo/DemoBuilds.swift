import Foundation

final class DemoBuilds: @unchecked Sendable {
    static let shared = DemoBuilds()
    private let lock = NSLock()
    private var initialized = false
    private var connections: [String: [String: Any]] = [:]
    private var triggersByScriptTag: [String: [[String: Any]]] = [:]

    private static let defaultTokenUuid = "f1e2d3c4-b5a6-4789-8123-456789abcdef"

    func response(method: String, parts: [String], body: [String: Any]?) -> [String: Any]? {
        lock.withLock {
            seedIfNeeded()
            switch (method, parts) {
            case ("GET", ["builds", "tokens"]):
                return DemoRouter.envelope([[
                    "build_token_uuid": Self.defaultTokenUuid,
                    "build_token_name": "Kivotos Cloud Deploy Token",
                    "cloudflare_token_id": DemoData.hex(91),
                    "created_on": DemoData.ago(hours: 24 * 60)
                ]])
            case ("GET", let path) where path.count == 4 && path[0] == "builds" && path[1] == "workers" && path[3] == "triggers":
                return DemoRouter.envelope(triggersByScriptTag[path[2]] ?? [])
            case ("PUT", ["builds", "repos", "connections"]):
                let connectionId = UUID().uuidString.lowercased()
                let connection: [String: Any] = [
                    "repo_connection_uuid": connectionId,
                    "provider_type": body?["provider_type"] as? String ?? "github",
                    "provider_account_id": body?["provider_account_id"] as? String ?? "",
                    "provider_account_name": body?["provider_account_name"] as? String ?? "",
                    "repo_id": body?["repo_id"] as? String ?? "",
                    "repo_name": body?["repo_name"] as? String ?? "",
                    "created_on": DemoData.iso(.now),
                    "modified_on": DemoData.iso(.now)
                ]
                connections[connectionId] = connection
                return DemoRouter.envelope(connection)
            case ("DELETE", let path) where path.count == 4 && path[0] == "builds" && path[1] == "repos" && path[2] == "connections":
                connections.removeValue(forKey: path[3])
                return DemoRouter.envelope(NSNull())
            case ("POST", ["builds", "triggers"]):
                let scriptTag = body?["external_script_id"] as? String ?? ""
                let connectionId = body?["repo_connection_uuid"] as? String ?? ""
                let triggerId = UUID().uuidString.lowercased()
                var trigger: [String: Any] = [
                    "trigger_uuid": triggerId,
                    "external_script_id": scriptTag,
                    "trigger_name": body?["trigger_name"] as? String ?? "Production",
                    "build_command": body?["build_command"] as? String ?? "",
                    "deploy_command": body?["deploy_command"] as? String ?? "npx wrangler deploy",
                    "root_directory": body?["root_directory"] as? String ?? "/",
                    "branch_includes": body?["branch_includes"] as? [String] ?? ["main"],
                    "branch_excludes": body?["branch_excludes"] as? [String] ?? [],
                    "path_includes": body?["path_includes"] as? [String] ?? ["*"],
                    "path_excludes": body?["path_excludes"] as? [String] ?? [],
                    "build_caching_enabled": body?["build_caching_enabled"] as? Bool ?? true,
                    "build_token_uuid": body?["build_token_uuid"] as? String ?? Self.defaultTokenUuid,
                    "created_on": DemoData.iso(.now),
                    "modified_on": DemoData.iso(.now)
                ]
                if let connection = connections[connectionId] {
                    trigger["repo_connection"] = connection
                }
                var existing = triggersByScriptTag[scriptTag] ?? []
                existing.append(trigger)
                triggersByScriptTag[scriptTag] = existing
                return DemoRouter.envelope(trigger)
            case ("PATCH", let path) where path.count == 3 && path[0] == "builds" && path[1] == "triggers":
                return updateTrigger(triggerId: path[2], body: body ?? [:])
            case ("DELETE", let path) where path.count == 3 && path[0] == "builds" && path[1] == "triggers":
                deleteTrigger(triggerId: path[2])
                return DemoRouter.envelope(NSNull())
            case ("POST", let path) where path.count == 4 && path[0] == "builds" && path[1] == "triggers" && path[3] == "builds":
                let branch = body?["branch"] as? String ?? "main"
                return DemoRouter.envelope([
                    "build_uuid": UUID().uuidString.lowercased(),
                    "status": "queued",
                    "created_on": DemoData.iso(.now),
                    "build_trigger_metadata": [
                        "branch": branch,
                        "build_trigger_source": "manual"
                    ]
                ])
            case ("POST", let path) where path.count == 4 && path[0] == "builds" && path[1] == "triggers" && path[3] == "purge_build_cache":
                return DemoRouter.envelope(NSNull())
            case ("GET", let path) where path.count == 6 && path[0] == "builds" && path[1] == "repos" && path[5] == "config_autofill":
                return DemoRouter.envelope([
                    "config_file": "wrangler.jsonc",
                    "package_manager": "npm",
                    "root_directory": "/",
                    "scripts": ["build": "npm run build", "deploy": "npx wrangler deploy"]
                ])
            default:
                return nil
            }
        }
    }

    private func updateTrigger(triggerId: String, body: [String: Any]) -> [String: Any]? {
        for (scriptTag, var triggers) in triggersByScriptTag {
            guard let index = triggers.firstIndex(where: { ($0["trigger_uuid"] as? String) == triggerId }) else {
                continue
            }
            var updated = triggers[index]
            for (key, value) in body {
                updated[key] = value
            }
            updated["modified_on"] = DemoData.iso(.now)
            triggers[index] = updated
            triggersByScriptTag[scriptTag] = triggers
            return DemoRouter.envelope(updated)
        }
        return nil
    }

    private func deleteTrigger(triggerId: String) {
        for (scriptTag, triggers) in triggersByScriptTag {
            triggersByScriptTag[scriptTag] = triggers.filter { ($0["trigger_uuid"] as? String) != triggerId }
        }
    }

    private func seedIfNeeded() {
        guard !initialized else { return }
        initialized = true
        let connectedScripts = ["schale-gateway", "momotalk-compress"]
        for (index, scriptName) in connectedScripts.enumerated() {
            let scriptTag = DemoData.hex(DemoData.stableHash(scriptName))
            let connectionId = "11111111-2222-4333-8444-55555555550\(index)"
            let connection: [String: Any] = [
                "repo_connection_uuid": connectionId,
                "provider_type": "github",
                "provider_account_id": "482190",
                "provider_account_name": "kivotos-cloud",
                "repo_id": String(710_200_300 + index),
                "repo_name": scriptName,
                "created_on": DemoData.ago(hours: 24 * 45),
                "modified_on": DemoData.ago(hours: 12)
            ]
            connections[connectionId] = connection
            triggersByScriptTag[scriptTag] = [[
                "trigger_uuid": "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeee0\(index)",
                "external_script_id": scriptTag,
                "trigger_name": "Production",
                "build_command": "npm run build",
                "deploy_command": "npx wrangler deploy",
                "root_directory": "/",
                "branch_includes": ["main"],
                "branch_excludes": [],
                "path_includes": ["*"],
                "path_excludes": [],
                "build_caching_enabled": true,
                "build_token_uuid": Self.defaultTokenUuid,
                "repo_connection": connection,
                "created_on": DemoData.ago(hours: 24 * 45),
                "modified_on": DemoData.ago(hours: 12)
            ]]
        }
    }
}
