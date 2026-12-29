import Foundation
import WebKit

enum AdBlocker {
    static let ruleListIdentifier = "com.stormyjatin.netmirror.adblock.v1"

    static func loadRuleList(completion: @escaping (WKContentRuleList?) -> Void) {
        let store = WKContentRuleListStore.default()!

        store.lookUpContentRuleList(forIdentifier: ruleListIdentifier) { existing, _ in
            if let existing {
                DispatchQueue.main.async { completion(existing) }
                return
            }

            guard let url = Bundle.main.url(forResource: "adblock_rules", withExtension: "json"),
                  let json = try? String(contentsOf: url, encoding: .utf8) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            store.compileContentRuleList(
                forIdentifier: ruleListIdentifier,
                encodedContentRuleList: json
            ) { compiled, error in
                if let error {
                    print("[AdBlocker] compile error: \(error.localizedDescription)")
                }
                DispatchQueue.main.async { completion(compiled) }
            }
        }
    }

    static func loadHookScript() -> String? {
        guard let url = Bundle.main.url(forResource: "hook", withExtension: "js") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}
