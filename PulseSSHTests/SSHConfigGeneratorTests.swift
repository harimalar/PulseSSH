// SSHConfigGeneratorTests.swift
// PulseSSH — Unit tests for SSH config generation.

import XCTest
@testable import PulseSSH

final class SSHConfigGeneratorTests: XCTestCase {

    var generator: SSHConfigGenerator!

    override func setUp() {
        super.setUp()
        generator = SSHConfigGenerator()
    }

    func testSnippetBasic() {
        var p = SSHProfile()
        p.name = "web"
        p.host = "web.example.com"
        p.port = 22
        p.user = "deploy"
        let out = generator.generateSnippet(for: p)
        XCTAssertTrue(out.contains("Host web"))
        XCTAssertTrue(out.contains("HostName web.example.com"))
        XCTAssertTrue(out.contains("User deploy"))
        XCTAssertTrue(out.contains("Port 22"))
    }

    func testSnippetNonDefaultPort() {
        var p = SSHProfile()
        p.name = "custom"
        p.host = "host.example.com"
        p.port = 2222
        let out = generator.generateSnippet(for: p)
        XCTAssertTrue(out.contains("Port 2222"))
    }

    func testSnippetIdentityAndProxyJump() {
        var p = SSHProfile()
        p.name = "app"
        p.host = "10.0.0.1"
        p.user = "ubuntu"
        p.identityFile = "/Users/me/.ssh/app.pem"
        p.jumpHost = "bastion"
        let out = generator.generateSnippet(for: p)
        XCTAssertTrue(out.contains("IdentityFile"))
        XCTAssertTrue(out.contains("ProxyJump bastion"))
    }

    func testSnippetLocalForward() {
        var p = SSHProfile()
        p.name = "tunnel"
        p.host = "db.example.com"
        p.localForwards = [
            SSHTunnel(kind: .local, bindPort: 5432, host: "localhost", hostPort: 5432)
        ]
        let out = generator.generateSnippet(for: p)
        XCTAssertTrue(out.contains("LocalForward"))
        XCTAssertTrue(out.contains("5432"))
    }

    func testFullConfigOrdering() {
        var a = SSHProfile()
        a.name = "a"
        a.host = "a.example.com"
        a.configOrder = 1
        var b = SSHProfile()
        b.name = "b"
        b.host = "b.example.com"
        b.configOrder = 0
        let out = generator.generateConfig(profiles: [a, b])
        let aIndex = out.range(of: "Host a")!.lowerBound
        let bIndex = out.range(of: "Host b")!.lowerBound
        XCTAssertLessThan(bIndex, aIndex)
    }

    func testCommentBlockInOutput() {
        var p = SSHProfile()
        p.name = "prod"
        p.host = "prod.example.com"
        p.commentBlock = "# Production server\n"
        let out = generator.generateSnippet(for: p)
        XCTAssertTrue(out.contains("# Production server"))
        XCTAssertTrue(out.contains("Host prod"))
    }
}
