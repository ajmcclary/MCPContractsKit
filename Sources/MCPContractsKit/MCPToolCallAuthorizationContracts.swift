import Foundation

/// Host-issued origin lineage for one MCP connection.
///
/// Issued by the host application from verified state (run-scoped policy
/// install + PID-descendant admission) — never from client-supplied metadata.
/// Client/model/plugin names can only RESTRICT authority (an agent-origin
/// connection gets more denials); they never grant.
///
/// Those are obligations on the host: this type stores the values it is given
/// and does not verify them, check them for consistency, or enforce the expiry.
public struct MCPConnectionOriginLineage: Equatable, Sendable {
	/// Verified originating agent provider hint (opaque provider family
	/// strings, e.g. "opencode", "codex", "claude"), or nil for a connection
	/// not admitted through an agent run policy.
	public let originProvider: String?
	/// The host run this connection is bound to, when verified.
	public let parentRunID: UUID?
	/// Ancestor provider chain for delegated work (closest first).
	public let ancestorProviders: [String]
	/// Delegation depth: 0 = external/unbound, 1 = direct agent-launched
	/// connection, >1 = re-delegated.
	public let delegationDepth: Int
	/// Optional expiry for the issued capability, in whole seconds since the
	/// Unix epoch; nil when the host set none. The host's authorizer compares
	/// it with `MCPToolCallAuthorizationInput.nowEpochSeconds`.
	public let expiresAtEpochSeconds: Int?
	/// Canonical workspace root bound to the run, when known.
	public let workspaceRootPath: String?

	/// Records lineage the host has already verified. Pass nil (or an empty
	/// chain) for anything the host could not establish, rather than a value
	/// claimed by the client.
	public init(
		originProvider: String?,
		parentRunID: UUID?,
		ancestorProviders: [String],
		delegationDepth: Int,
		expiresAtEpochSeconds: Int?,
		workspaceRootPath: String?
	) {
		self.originProvider = originProvider
		self.parentRunID = parentRunID
		self.ancestorProviders = ancestorProviders
		self.delegationDepth = delegationDepth
		self.expiresAtEpochSeconds = expiresAtEpochSeconds
		self.workspaceRootPath = workspaceRootPath
	}

	/// Lineage for a connection about which the host has verified nothing: depth
	/// 0, an empty ancestor chain, and every optional field nil.
	///
	/// This describes the absence of evidence. How to treat such a connection
	/// is up to the host's rules.
	public static let externalUnknown = MCPConnectionOriginLineage(
		originProvider: nil,
		parentRunID: nil,
		ancestorProviders: [],
		delegationDepth: 0,
		expiresAtEpochSeconds: nil,
		workspaceRootPath: nil
	)
}

/// The call-time authorization outcome vocabulary an application's authorizer
/// returns. The rules that produce it — and their user-facing messages — stay
/// application-owned.
///
/// A decision is a plain value. The host must act on it: this package neither
/// runs tools, prompts for approval, nor blocks calls.
public enum MCPToolCallAuthorizationDecision: Equatable, Sendable {
	/// The host's rules permit the call.
	case allow
	/// The host should obtain approval before running the call. `reason` is
	/// host-written text explaining why approval is needed.
	case requireApproval(reason: String)
	/// The host should not run the call. `message` is host-written text
	/// explaining the refusal.
	case deny(message: String)
}

/// Complete input for one call-time decision, assembled by the host
/// immediately before service invocation.
///
/// The input is an immutable snapshot of evidence, not a grant. It stores every
/// value as supplied: it does not resolve aliases, check that a tool exists, or
/// reconcile the tool sets with each other. Those steps, and the rules that turn
/// the evidence into an `MCPToolCallAuthorizationDecision`, belong to the host.
public struct MCPToolCallAuthorizationInput: Sendable {
	/// The tool name the host's rules evaluate, exactly as supplied.
	///
	/// When callers may use aliases, resolve the requested name with
	/// `MCPToolAliasResolver.canonicalTool(named:)` first and pass the result's
	/// `rawValue`. Otherwise an alias will not match a canonical name in
	/// `restrictedTools` or `additionalTools`.
	public let toolName: String
	/// Tool names the host marks as restricted for this connection. Use the same
	/// spelling as `toolName`, normally canonical; entries are not resolved.
	public let restrictedTools: Set<String>
	/// Tool names the host marks as additional for this connection, spelled like
	/// `restrictedTools`. The package defines no precedence between the two sets.
	public let additionalTools: Set<String>
	/// Whether host policy lets this connection use agent external-control
	/// tools. The host defines which tools those are.
	public let allowsAgentExternalControlTools: Bool
	/// Result of the host's role-advertisement policy for this connection,
	/// when the tool is role-gated; nil when not applicable.
	public let exploreRoleAllowed: Bool?
	/// Host-issued origin of the connection making the call.
	public let lineage: MCPConnectionOriginLineage
	/// Raw target hint extracted from the call's arguments for agent-control
	/// tools (`model_id`/`agent`), used for same-provider recursion detection
	/// when the target provider is determinable from the request itself.
	/// Unlike `lineage`, this comes from the caller and is not verified.
	public let requestedAgentTargetHint: String?
	/// The time of the decision, in whole seconds since the Unix epoch, for
	/// comparison with `MCPConnectionOriginLineage.expiresAtEpochSeconds`.
	public let nowEpochSeconds: Int

	/// Captures the evidence for one call.
	///
	/// `requestedAgentTargetHint` defaults to nil. `nowEpochSeconds` defaults to
	/// the system clock when the input is created, so build a new input for each
	/// call, and pass an explicit value for repeatable tests.
	public init(
		toolName: String,
		restrictedTools: Set<String>,
		additionalTools: Set<String>,
		allowsAgentExternalControlTools: Bool,
		exploreRoleAllowed: Bool?,
		lineage: MCPConnectionOriginLineage,
		requestedAgentTargetHint: String? = nil,
		nowEpochSeconds: Int = Int(Date().timeIntervalSince1970)
	) {
		self.toolName = toolName
		self.restrictedTools = restrictedTools
		self.additionalTools = additionalTools
		self.allowsAgentExternalControlTools = allowsAgentExternalControlTools
		self.exploreRoleAllowed = exploreRoleAllowed
		self.lineage = lineage
		self.requestedAgentTargetHint = requestedAgentTargetHint
		self.nowEpochSeconds = nowEpochSeconds
	}
}
