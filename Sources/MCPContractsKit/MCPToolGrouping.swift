import Foundation

/// Tool-group membership algebra over app-supplied group vocabulary (raw
/// values are the user-facing group names a CLI parses; `allCases` declaration
/// order is the canonical presentation order).
///
/// Mirrors the live semantics RepoPrompt's CLI group catalog pinned before
/// extraction:
/// - forward derivation unions the tool sets of the requested groups;
/// - `groups(forToolNamed:)` returns groups in `allCases` order and resolves
///   names exactly as `MCPToolAliasResolver.canonicalTool(named:)` does over
///   the aliases supplied at init (unknown names belong to no group; a map
///   built with `init(mapping:)` has no aliases, so canonical names only);
/// - not every tool must be grouped — ungrouped tools are a deliberate,
///   pinnable state.
///
/// Membership is descriptive. A group named for read-only tools, for example,
/// neither enforces that property nor permits a call; a host that wants
/// membership to affect authorization must say so in its own rules.
public struct MCPToolGroupMap<Group, Tool: MCPToolIdentifying>: Sendable
where Group: RawRepresentable, Group: CaseIterable, Group: Hashable, Group: Sendable, Group.RawValue == String {
	/// Group membership keyed by group. A tool may appear in several groups,
	/// and a group with no entry has no tools.
	public let mapping: [Group: Set<Tool>]

	private let aliasResolver: MCPToolAliasResolver<Tool>

	/// Creates a map whose name lookups recognize canonical names only.
	///
	/// - Parameter mapping: the member tools of each group.
	public init(mapping: [Group: Set<Tool>]) {
		self.init(mapping: mapping, aliases: [:])
	}

	/// Creates a map whose name lookups also recognize aliases.
	///
	/// Pass the same table the host gives its `MCPToolAliasResolver`; the map
	/// keeps its own copy, so differing tables can disagree about a name.
	///
	/// - Parameters:
	///   - mapping: the member tools of each group.
	///   - aliases: legacy/compat names keyed by alias wire name, as given to
	///     `MCPToolAliasResolver`; name lookups resolve them to their
	///     canonical tool.
	public init(mapping: [Group: Set<Tool>], aliases: [String: Tool]) {
		self.mapping = mapping
		self.aliasResolver = MCPToolAliasResolver(aliases: aliases)
	}

	/// The union of the requested groups' tools; empty when `groups` is empty
	/// or none of them has members.
	public func tools(for groups: [Group]) -> Set<Tool> {
		groups.reduce(into: Set<Tool>()) { partialResult, group in
			partialResult.formUnion(mapping[group] ?? [])
		}
	}

	/// The canonical wire names of `tools(for:)`. Aliases are never included.
	public func toolNames(for groups: [Group]) -> Set<String> {
		Set(tools(for: groups).map(\.rawValue))
	}

	/// Resolves `name` like `MCPToolAliasResolver.canonicalTool(named:)` over
	/// the supplied aliases, so an alias and its canonical name agree. Result
	/// order is `Group.allCases` declaration order.
	///
	/// An empty result means either that `name` is unknown or that its tool is
	/// ungrouped. Use `MCPToolAliasResolver.canonicalTool(named:)` to tell the
	/// two apart.
	public func groups(forToolNamed name: String) -> [Group] {
		guard let tool = aliasResolver.canonicalTool(named: name) else { return [] }
		return Group.allCases.filter { mapping[$0]?.contains(tool) ?? false }
	}

	/// Whether the tool named `toolName` (canonical or supplied alias) belongs
	/// to at least one of `groups`.
	///
	/// Returns false for unknown names, ungrouped tools and an empty `groups`.
	/// The result reports membership, not permission.
	public func isInGroups(_ toolName: String, groups: [Group]) -> Bool {
		!Set(self.groups(forToolNamed: toolName)).isDisjoint(with: groups)
	}
}
