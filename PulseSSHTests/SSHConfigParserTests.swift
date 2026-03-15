// SSHConfigParserTests.swift
// PulseSSH — Unit tests for SSH config parsing.

import XCTest
@testable import PulseSSH

final class SSHConfigParserTests: XCTestCase {

    var parser: SSHConfigParser!

    override func setUp() {
        super.setUp()
        parser = SSHConfigParser()
    }

    func testSimpleHost() {
        let config = """
        Host myserver
          HostName 192.168.1.1
          User deploy
          Port 22
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        let p = result.profiles[0]
        XCTAssertEqual(p.name, "myserver")
        XCTAssertEqual(p.host, "192.168.1.1")
        XCTAssertEqual(p.port, 22)
        XCTAssertEqual(p.user, "deploy")
    }

    func testHostNameDifferentFromHost() {
        let config = """
        Host prod
          HostName prod.example.com
          User admin
          Port 2222
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        let p = result.profiles[0]
        XCTAssertEqual(p.name, "prod")
        XCTAssertEqual(p.host, "prod.example.com")
        XCTAssertEqual(p.port, 2222)
        XCTAssertEqual(p.user, "admin")
    }

    func testIdentityFileAndProxyJump() {
        let config = """
        Host jump
          HostName jump.example.com
          User ubuntu
          IdentityFile ~/.ssh/jump.pem
          ProxyJump none
        Host app
          HostName 10.0.0.5
          User app
          ProxyJump ubuntu@jump
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 2)
        let jump = result.profiles.first { $0.name == "jump" }!
        XCTAssertNotNil(jump.identityFile)
        XCTAssertTrue(jump.identityFile!.contains("jump.pem") || jump.identityFile!.contains(".ssh"))
        let app = result.profiles.first { $0.name == "app" }!
        XCTAssertEqual(app.host, "10.0.0.5")
        XCTAssertEqual(app.jumpHost, "ubuntu@jump")
    }

    func testLocalForward() {
        let config = """
        Host tunnel
          HostName db.example.com
          LocalForward 5432 localhost:5432
          LocalForward 8080 127.0.0.1:80
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        let p = result.profiles[0]
        XCTAssertEqual(p.localForwards.count, 2)
    }

    func testCommentsPreserved() {
        let config = """
        # Production server
        Host prod
          HostName prod.example.com
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        XCTAssertNotNil(result.profiles[0].commentBlock)
        XCTAssertTrue(result.profiles[0].commentBlock!.contains("Production"))
    }

    func testMatchBlockIgnored() {
        let config = """
        Host *
          SetEnv FOO=1
        Match host server
          User foo
        Host only
          HostName only.example.com
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        XCTAssertEqual(result.profiles[0].name, "only")
    }

    func testMultipleHostPatternsUsesFirst() {
        let config = """
        Host server server-alias
          HostName server.example.com
          User root
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        XCTAssertEqual(result.profiles[0].name, "server")
    }

    func testStrictHostKeyChecking() {
        let config = """
        Host strict
          HostName strict.example.com
          StrictHostKeyChecking no
        """
        let result = parser.parse(config)
        XCTAssertEqual(result.profiles.count, 1)
        XCTAssertEqual(result.profiles[0].knownHostsBehavior, .add)
    }
}
