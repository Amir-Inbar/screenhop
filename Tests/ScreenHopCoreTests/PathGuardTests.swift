import Testing
@testable import ScreenHopCore

/// Path validation is tested with a *fake* filesystem resolver. No test here
/// writes, deletes, or passes a real directory to anything that modifies it.
@Suite("PathGuard")
struct PathGuardTests {
    static let home = "/Users/alice"
    static let root = "/Users/alice/code/screenhop"

    /// Fake filesystem: existing paths -> canonical path (symlinks resolved).
    static func fakeResolver(_ extra: [String: String] = [:]) -> PathGuard.Resolver {
        var fs: [String: String] = [
            "/": "/",
            "/Users": "/Users",
            "/Users/alice": "/Users/alice",
            "/Users/alice/code": "/Users/alice/code",
            root: root,
            root + "/build": root + "/build",
            "/tmp": "/private/tmp",
            "/private": "/private",
            "/private/tmp": "/private/tmp",
            "/Applications": "/Applications",
            "/System": "/System",
            "/Library": "/Library",
            "/Users/alice/.ssh": "/Users/alice/.ssh",
        ]
        for (k, v) in extra { fs[k] = v }
        let snapshot = fs
        return { snapshot[$0] }
    }

    func makeGuard(_ extra: [String: String] = [:]) throws -> PathGuard {
        try PathGuard(workspaceRoot: Self.root, home: Self.home, resolver: Self.fakeResolver(extra))
    }

    @Test func acceptsNewDirectoryInsideWorkspace() throws {
        let g = try makeGuard()
        #expect(g.validateDestination(Self.root + "/build/stage-1") == .success(Self.root + "/build/stage-1"))
    }

    @Test func rejectsEmpty() throws {
        #expect(try makeGuard().validateDestination("") == .failure(.empty))
    }

    @Test func rejectsRelative() throws {
        #expect(try makeGuard().validateDestination("build/x") == .failure(.notAbsolute("build/x")))
    }

    @Test func rejectsTraversal() throws {
        #expect(try makeGuard().validateDestination(Self.root + "/build/../../..") == .failure(.traversalComponent("..")))
        #expect(try makeGuard().validateDestination(Self.root + "/./build") == .failure(.traversalComponent(".")))
    }

    @Test func rejectsWorkspaceRootItself() throws {
        #expect(try makeGuard().validateDestination(Self.root) == .failure(.equalsWorkspaceRoot))
        #expect(try makeGuard().validateDestination(Self.root + "/") == .failure(.equalsWorkspaceRoot))
    }

    @Test(arguments: ["/Users/alice", "/Users/alice/", "/Users", "/", "/USERS/ALICE", "/users/alice"])
    func rejectsHomeAndAncestors(path: String) throws {
        let result = try makeGuard().validateDestination(path)
        guard case .failure(.homeOrAncestorOfHome) = result else { Issue.record("\(path) -> \(result)"); return }
    }

    @Test(arguments: ["/Applications", "/Applications/ScreenHop.app", "/System/Library", "/Library/Foo",
                      "/usr/local/bin", "/tmp", "/private/tmp", "/etc/hosts"])
    func rejectsSystemLocations(path: String) throws {
        let result = try makeGuard().validateDestination(path)
        guard case .failure(let r) = result else { Issue.record("accepted \(path)"); return }
        if case .protectedLocation = r { return }
        Issue.record("unexpected rejection \(r) for \(path)")
    }

    @Test(arguments: ["/Users/alice/.ssh/x", "/Users/alice/Library/Preferences/x", "/Users/alice/.claude/x",
                      "/Users/alice/.hammerspoon/init.lua"])
    func rejectsSensitiveHomeLocations(path: String) throws {
        let result = try makeGuard().validateDestination(path)
        guard case .failure(.protectedLocation) = result else { Issue.record("\(path) -> \(result)"); return }
    }

    @Test func rejectsOtherUserProjects() throws {
        #expect(try makeGuard().validateDestination("/Users/alice/code/other/build")
                == .failure(.outsideWorkspace("/Users/alice/code/other/build")))
        // Sibling with a shared name prefix must not count as "inside".
        #expect(try makeGuard().validateDestination("/Users/alice/code/screenhop-evil/x")
                == .failure(.outsideWorkspace("/Users/alice/code/screenhop-evil/x")))
    }

    @Test func rejectsSymlinkEscapingWorkspace() throws {
        // build/link -> /Users/alice (HOME)
        let g = try makeGuard([Self.root + "/build/link": "/Users/alice"])
        #expect(g.validateDestination(Self.root + "/build/link") == .failure(.homeOrAncestorOfHome("/Users/alice")))
        // build/docs -> /Users/alice/Documents: inside HOME but outside the workspace
        let g2 = try makeGuard([Self.root + "/build/docs": "/Users/alice/Documents"])
        #expect(g2.validateDestination(Self.root + "/build/docs/new")
                == .failure(.outsideWorkspace("/Users/alice/Documents/new")))
    }

    @Test func acceptsSymlinkStayingInsideWorkspace() throws {
        let g = try makeGuard([Self.root + "/out": Self.root + "/build"])
        #expect(g.validateDestination(Self.root + "/out/stage") == .success(Self.root + "/build/stage"))
    }

    @Test func failsClosedWhenNothingResolves() {
        let nothing: PathGuard.Resolver = { _ in nil }
        #expect(throws: PathGuard.Rejection.self) {
            try PathGuard(workspaceRoot: Self.root, home: Self.home, resolver: nothing)
        }
    }

    @Test(arguments: ["/", "/Users", "/Users/alice", "/Applications", "/Users/alice/.ssh", "/Users/alice/Library", ""])
    func rejectsDangerousWorkspaceRoots(root: String) {
        #expect(throws: PathGuard.Rejection.self) {
            try PathGuard(workspaceRoot: root, home: Self.home, resolver: Self.fakeResolver())
        }
    }

    /// Read-only use of the real resolver: /tmp is a real system symlink.
    @Test func realResolverCanonicalizesWithoutWriting() {
        let c = PathGuard.canonicalize("/tmp/screenhop-nonexistent-\(UInt32.random(in: 0...UInt32.max))",
                                       resolver: PathGuard.realpathResolver)
        #expect(c?.hasPrefix("/private/tmp/screenhop-nonexistent-") == true)
    }
}
