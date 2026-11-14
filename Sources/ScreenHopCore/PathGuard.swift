import Foundation

/// Validates filesystem destinations before any write performed by ScreenHop
/// tooling (packaging, staging, installers).
///
/// Design rules (see docs/security.md):
/// * Pure decision logic. Symlink resolution is injected via `resolver`, so
///   tests never need to touch real, valuable directories.
/// * Fail closed: any path that cannot be canonicalized is rejected.
/// * Allow-list first: a destination is accepted only if it is *strictly
///   inside* the canonical workspace root. Deny-list checks (HOME, system
///   directories, sensitive dotfiles) are defense in depth.
/// * No deletion API exists here, on purpose.
public struct PathGuard: Sendable {
    public enum Rejection: Error, Equatable, Sendable {
        case empty
        case notAbsolute(String)
        case traversalComponent(String)
        case unresolvable(String)
        case invalidWorkspaceRoot(String)
        case equalsWorkspaceRoot
        case outsideWorkspace(String)
        case homeOrAncestorOfHome(String)
        case protectedLocation(String)
    }

    /// Returns the canonical (symlink-free) form of an *existing* path, or nil
    /// if the path does not exist or cannot be resolved.
    public typealias Resolver = @Sendable (String) -> String?

    /// Directories that must never be a destination, nor an ancestor of one
    /// outside the workspace. Compared case-insensitively (APFS default).
    static let protectedExact: [String] = [
        "/", "/System", "/Library", "/Applications", "/Users", "/Volumes",
        "/usr", "/bin", "/sbin", "/etc", "/var", "/tmp", "/opt", "/dev",
        "/cores", "/private", "/private/etc", "/private/var", "/private/tmp", "/Network",
    ]
    /// Nothing inside these trees may ever be written by ScreenHop tooling.
    static let protectedTrees: [String] = [
        "/System", "/Library", "/Applications", "/usr", "/bin", "/sbin", "/etc",
        "/opt", "/dev", "/cores", "/private/etc", "/private/var/db",
    ]
    /// Sensitive per-user locations (relative to HOME).
    static let protectedHomeTrees: [String] = [
        ".ssh", ".aws", ".gnupg", ".claude", ".hammerspoon", ".config", "Library",
        ".gitconfig", ".zshrc", ".bashrc", ".profile",
    ]

    public let workspaceRoot: String
    public let home: String
    private let resolver: Resolver

    /// - Parameters:
    ///   - workspaceRoot: the approved workspace (will be canonicalized).
    ///   - home: the user's home directory (will be canonicalized).
    public init(workspaceRoot: String, home: String, resolver: @escaping Resolver = PathGuard.realpathResolver) throws {
        self.resolver = resolver
        guard let canonicalHome = Self.canonicalize(home, resolver: resolver), canonicalHome != "/" else {
            throw Rejection.unresolvable(home)
        }
        guard let root = Self.canonicalize(workspaceRoot, resolver: resolver) else {
            throw Rejection.invalidWorkspaceRoot(workspaceRoot)
        }
        if Self.isSameOrAncestor(root, of: canonicalHome)
            || Self.protectedExact.contains(where: { Self.equalFold($0, root) })
            || Self.protectedTrees.contains(where: { Self.isSameOrAncestor($0, of: root, fold: true) })
            || !Self.isStrictlyInside(root, canonicalHome) {
            throw Rejection.invalidWorkspaceRoot(root)
        }
        for sensitive in Self.protectedHomeTrees {
            if Self.isSameOrAncestor(canonicalHome + "/" + sensitive, of: root, fold: true) {
                throw Rejection.invalidWorkspaceRoot(root)
            }
        }
        self.workspaceRoot = root
        self.home = canonicalHome
    }

    /// Validates a destination path for writing. Returns its canonical form.
    public func validateDestination(_ path: String) -> Result<String, Rejection> {
        if path.isEmpty { return .failure(.empty) }
        guard path.hasPrefix("/") else { return .failure(.notAbsolute(path)) }
        if let bad = Self.components(path).first(where: { $0 == "." || $0 == ".." }) {
            return .failure(.traversalComponent(bad))
        }
        guard let canonical = Self.canonicalize(path, resolver: resolver) else {
            return .failure(.unresolvable(path))
        }
        // Deny-list (defense in depth), case-insensitive.
        if Self.isSameOrAncestor(canonical, of: home, fold: true) {
            return .failure(.homeOrAncestorOfHome(canonical))
        }
        if Self.protectedExact.contains(where: { Self.equalFold($0, canonical) })
            || Self.protectedTrees.contains(where: { Self.isSameOrAncestor($0, of: canonical, fold: true) }) {
            return .failure(.protectedLocation(canonical))
        }
        for sensitive in Self.protectedHomeTrees
        where Self.isSameOrAncestor(home + "/" + sensitive, of: canonical, fold: true) {
            return .failure(.protectedLocation(canonical))
        }
        // Allow-list: strictly inside the workspace (exact case).
        if canonical == workspaceRoot { return .failure(.equalsWorkspaceRoot) }
        guard Self.isStrictlyInside(canonical, workspaceRoot) else {
            return .failure(.outsideWorkspace(canonical))
        }
        return .success(canonical)
    }

    // MARK: - Canonicalization

    /// Canonicalizes `path` by resolving its deepest existing ancestor with
    /// `resolver` and appending the not-yet-existing remainder. Rejects (nil)
    /// relative paths, `.`/`..` components, and unresolvable ancestors.
    public static func canonicalize(_ path: String, resolver: Resolver) -> String? {
        guard path.hasPrefix("/") else { return nil }
        let parts = components(path)
        if parts.contains(where: { $0 == "." || $0 == ".." }) { return nil }
        var existingCount = parts.count
        while existingCount >= 0 {
            let prefix = "/" + parts.prefix(existingCount).joined(separator: "/")
            if let resolved = resolver(prefix) {
                guard resolved.hasPrefix("/") else { return nil }
                let rest = parts.dropFirst(existingCount)
                let base = resolved == "/" ? "" : resolved
                let joined = rest.isEmpty ? resolved : base + "/" + rest.joined(separator: "/")
                return joined
            }
            existingCount -= 1
        }
        return nil // not even "/" resolved: fail closed
    }

    /// Real resolver backed by realpath(3). Read-only.
    public static let realpathResolver: Resolver = { path in
        guard let ptr = realpath(path, nil) else { return nil }
        defer { free(ptr) }
        return String(cString: ptr)
    }

    // MARK: - Helpers

    static func components(_ path: String) -> [String] {
        path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    }

    static func equalFold(_ a: String, _ b: String) -> Bool {
        a.lowercased() == b.lowercased()
    }

    /// True if `child` is strictly below `parent` (exact case).
    static func isStrictlyInside(_ child: String, _ parent: String) -> Bool {
        let p = parent == "/" ? "/" : parent + "/"
        return child.count > p.count - 1 && child.hasPrefix(p)
    }

    /// True if `a` equals `b` or is an ancestor of `b`.
    static func isSameOrAncestor(_ a: String, of b: String, fold: Bool = false) -> Bool {
        let x = fold ? a.lowercased() : a
        let y = fold ? b.lowercased() : b
        if x == y { return true }
        if x == "/" { return true }
        return y.hasPrefix(x + "/")
    }
}
