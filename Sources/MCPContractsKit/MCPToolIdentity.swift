import Foundation

/// The closed tool-inventory shape: a string-raw-valued, case-iterable identity
/// type whose raw values are the stable wire names used in MCP discovery,
/// dispatch, policy, and integration allowlists.
///
/// An application declares one enum per served catalog (RepoPrompt's
/// `MCPToolID` is the founding conformer) and keeps full ownership of the case
/// inventory; this package owns only the shape and the deterministic
/// resolution/derivation mechanisms that operate on it.
///
/// Conforming says only that a tool exists in the inventory. It does not say
/// that the tool is advertised, or that any caller may invoke it.
public protocol MCPToolIdentifying: RawRepresentable, CaseIterable, Hashable, Sendable
where RawValue == String {}

/// Alias-aware canonical-name resolution over a closed tool inventory.
///
/// Mirrors the live semantics RepoPrompt's catalog pinned before extraction:
/// - `allRecognizedNames` is the canonical wire names plus every alias key
///   (the historical permission-allowlist set);
/// - `canonicalTool(named:)` resolves a canonical name first, then an alias,
///   and returns nil for unknown names.
///
/// Matching is exact: names are not trimmed or case-folded. A successful
/// lookup identifies a tool; it does not authorize a call to it. The resolver
/// returns only the canonical tool, so a host that needs the requested
/// spelling (for logging or error text) must keep it.
public struct MCPToolAliasResolver<Tool: MCPToolIdentifying>: Sendable {
	/// Legacy/compat names recognized in permission matching but never served
	/// in MCP discovery, keyed by the alias wire name.
	///
	/// A key that equals a canonical wire name never takes effect in
	/// `canonicalTool(named:)`, because canonical names resolve first.
	public let aliases: [String: Tool]

	/// Creates a resolver over an application-owned alias table.
	///
	/// The table is stored as given: keys that collide with canonical names
	/// are neither rejected nor reported.
	///
	/// - Parameter aliases: the canonical tool for each alias wire name. Pass
	///   an empty dictionary to recognize canonical names only.
	public init(aliases: [String: Tool]) {
		self.aliases = aliases
	}

	/// Every name recognized as one of the catalog's tools: canonical wire
	/// names plus alias keys.
	///
	/// This is a recognition set, not a set of permitted tools. To list only
	/// the names to serve in discovery, start from `Tool.allCases` instead,
	/// since this set includes aliases.
	public var allRecognizedNames: Set<String> {
		Set(Tool.allCases.map(\.rawValue)).union(aliases.keys)
	}

	/// Resolve a name (canonical or alias) to its canonical tool.
	///
	/// Use the result's `rawValue` where a canonical name is needed, such as
	/// `MCPToolCallAuthorizationInput.toolName`.
	///
	/// - Parameter name: the tool name as requested by the caller.
	/// - Returns: the canonical tool, or nil when `name` is neither a canonical
	///   name nor an alias. The host decides how to answer an unresolved name.
	public func canonicalTool(named name: String) -> Tool? {
		Tool(rawValue: name) ?? aliases[name]
	}
}
