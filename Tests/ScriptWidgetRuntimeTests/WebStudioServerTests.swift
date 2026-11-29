import XCTest
@testable import ScriptWidget

final class WebStudioServerTests: XCTestCase {
    private var root: URL!
    private var manager: ScriptManager!
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("WebStudioServerTests-" + UUID().uuidString)
        manager = ScriptManager(isBuild: false, scriptDirectoryOverride: root)
    }
    override func tearDownWithError() throws {
        manager = nil
        try? FileManager.default.removeItem(at: root)
        root = nil
    }
    @MainActor func testUnavailableLibraryFailsClosedBeforeListening() {
        let unavailable = ScriptManager(isBuild: false, unavailableReason: "Unavailable test library")
        let server = WebStudioServer(manager: unavailable)
        server.start()
        defer { server.stop() }
        XCTAssertFalse(server.isRunning)
        XCTAssertEqual(server.port, 0)
        XCTAssertNotNil(server.lastError)
    }

    func testParsesBoundedJSONRequest() throws {
        let payload = Data(#"{"code":"123456"}"#.utf8)
        var data = Data("POST /api/v1/pair HTTP/1.1\r\nHost: device\r\nContent-Type: application/json\r\nContent-Length: \(payload.count)\r\n\r\n".utf8)
        data.append(payload)

        let request = try XCTUnwrap(HTTPRequest.parse(data))
        XCTAssertEqual(request.method, "POST")
        XCTAssertEqual(request.path, "/api/v1/pair")
        XCTAssertEqual(request.headers["host"], "device")
        XCTAssertEqual(request.json?["code"] as? String, "123456")
    }

    func testWaitsForCompleteBody() {
        let data = Data("PUT /api/v1/document HTTP/1.1\r\nContent-Length: 20\r\n\r\nshort".utf8)
        XCTAssertNil(HTTPRequest.parse(data))
    }

    func testRejectsNegativeContentLength() {
        let data = Data("POST /api/v1/pair HTTP/1.1\r\nContent-Length: -1\r\n\r\n".utf8)
        XCTAssertNil(HTTPRequest.parse(data))
    }

    func testUsesFirstDuplicateQueryValueWithoutCrashing() throws {
        let data = Data("GET /api/v1/document?path=main.jsx&path=other.jsx HTTP/1.1\r\n\r\n".utf8)
        let request = try XCTUnwrap(HTTPRequest.parse(data))
        XCTAssertEqual(request.query["path"], "main.jsx")
    }

    func testDecodesFormEncodedQuerySpaces() throws {
        // Browsers' URLSearchParams encode spaces as "+"; package names such as
        // "My Widget" must still resolve, and an encoded "+" must stay literal.
        let data = Data("GET /api/v1/document?package=My+Widget&path=lib%2Fa+b%2B.js HTTP/1.1\r\nHost: x\r\n\r\n".utf8)
        let request = try XCTUnwrap(HTTPRequest.parse(data))
        XCTAssertEqual(request.query["package"], "My Widget")
        XCTAssertEqual(request.query["path"], "lib/a b+.js")
    }

    func testHTTPServerServesStudioAndAuthenticatedSession() async throws {
        let server = WebStudioServer(sessionLease: 5, manager: manager)
        await MainActor.run { server.start() }
        let port = try await waitForPort(server)
        defer { server.stop() }

        let (indexData, indexResponse) = try await URLSession.shared.data(from: URL(string: "http://127.0.0.1:\(port)/")!)
        XCTAssertEqual((indexResponse as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertTrue(String(decoding: indexData, as: UTF8.self).contains("ScriptWidget Web Studio"))

        var pairRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/pair")!)
        pairRequest.httpMethod = "POST"
        pairRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        pairRequest.httpBody = try JSONSerialization.data(withJSONObject: ["code": server.pairingCode])
        let (pairData, pairResponse) = try await URLSession.shared.data(for: pairRequest)
        XCTAssertEqual((pairResponse as? HTTPURLResponse)?.statusCode, 200)
        let token = try XCTUnwrap((try JSONSerialization.jsonObject(with: pairData) as? [String: Any])?["token"] as? String)
        XCTAssertFalse(server.diagnosticReport.contains(token))
        XCTAssertFalse(server.diagnosticReport.contains(server.pairingCode))

        let packageName = "WebStudio-P0-\(UUID().uuidString)"
        let initialSource = "const widget = <Text text=\"before\" />;"
        XCTAssertTrue(manager.saveScript(packageName: packageName, content: initialSource, imageCopyPath: nil).0)
        defer { _ = manager.deleteScript(packageName: packageName) }

        var packagesRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/packages")!)
        packagesRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        let (packagesData, packagesResponse) = try await URLSession.shared.data(for: packagesRequest)
        XCTAssertEqual((packagesResponse as? HTTPURLResponse)?.statusCode, 200)
        let packagesObject = try XCTUnwrap(try JSONSerialization.jsonObject(with: packagesData) as? [String: Any])
        let packages = try XCTUnwrap(packagesObject["packages"] as? [[String: Any]])
        XCTAssertTrue(packages.contains { $0["id"] as? String == packageName })

        var documentRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/document?package=\(packageName)&path=main.jsx")!)
        documentRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        let (documentData, documentResponse) = try await URLSession.shared.data(for: documentRequest)
        XCTAssertEqual((documentResponse as? HTTPURLResponse)?.statusCode, 200)
        let document = try XCTUnwrap(try JSONSerialization.jsonObject(with: documentData) as? [String: Any])
        let baseRevision = try XCTUnwrap(document["revision"] as? String)
        XCTAssertEqual(baseRevision.count, 64)

        var createRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/document")!)
        createRequest.httpMethod = "POST"
        createRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        createRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        createRequest.httpBody = try JSONSerialization.data(withJSONObject: ["package": packageName, "path": "source/helper.js"])
        let (_, createResponse) = try await URLSession.shared.data(for: createRequest)
        XCTAssertEqual((createResponse as? HTTPURLResponse)?.statusCode, 201)
        XCTAssertEqual(manager.getScriptPackage(packageName: packageName).readFile(relativePath: "source/helper.js").0, "")

        let updatedSource = "const widget = <Text text=\"saved through Web Studio\" />;"
        var saveRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/document")!)
        saveRequest.httpMethod = "PUT"
        saveRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        saveRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        saveRequest.httpBody = try JSONSerialization.data(withJSONObject: [
            "package": packageName,
            "path": "main.jsx",
            "content": updatedSource,
            "baseRevision": baseRevision,
        ])
        let (saveData, saveResponse) = try await URLSession.shared.data(for: saveRequest)
        XCTAssertEqual((saveResponse as? HTTPURLResponse)?.statusCode, 200)
        let savedDocument = try XCTUnwrap(try JSONSerialization.jsonObject(with: saveData) as? [String: Any])
        let savedRevision = try XCTUnwrap(savedDocument["revision"] as? String)
        let requestedPreview = try XCTUnwrap(savedDocument["preview"] as? [String: Any])
        XCTAssertEqual(requestedPreview["state"] as? String, "requested")
        XCTAssertEqual(requestedPreview["package"] as? String, packageName)
        XCTAssertEqual(requestedPreview["path"] as? String, "main.jsx")
        XCTAssertGreaterThan(try XCTUnwrap(requestedPreview["sequence"] as? Int), 0)
        XCTAssertEqual(manager.getScriptPackage(packageName: packageName).readMainFile().0, updatedSource)

        var eventsRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/events?after=0")!)
        eventsRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        let (eventsData, eventsResponse) = try await URLSession.shared.data(for: eventsRequest)
        XCTAssertEqual((eventsResponse as? HTTPURLResponse)?.statusCode, 200)
        let eventObject = try XCTUnwrap(try JSONSerialization.jsonObject(with: eventsData) as? [String: Any])
        let events = try XCTUnwrap(eventObject["events"] as? [[String: Any]])
        XCTAssertTrue(events.contains { $0["type"] as? String == "files.changed" })
        XCTAssertTrue(events.contains { $0["type"] as? String == "preview.requested" })

        var deleteRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/document?package=\(packageName)&path=source%2Fhelper.js")!)
        deleteRequest.httpMethod = "DELETE"
        deleteRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        let (_, deleteFileResponse) = try await URLSession.shared.data(for: deleteRequest)
        XCTAssertEqual((deleteFileResponse as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertNil(manager.getScriptPackage(packageName: packageName).readFile(relativePath: "source/helper.js").0)

        let conflictingSource = "const widget = <Text text=\"must not overwrite\" />;"
        saveRequest.httpBody = try JSONSerialization.data(withJSONObject: [
            "package": packageName,
            "path": "main.jsx",
            "content": conflictingSource,
            "baseRevision": baseRevision,
        ])
        let (conflictData, conflictResponse) = try await URLSession.shared.data(for: saveRequest)
        XCTAssertEqual((conflictResponse as? HTTPURLResponse)?.statusCode, 409)
        let conflict = try XCTUnwrap(try JSONSerialization.jsonObject(with: conflictData) as? [String: Any])
        XCTAssertEqual(conflict["currentContent"] as? String, updatedSource)
        XCTAssertEqual(conflict["currentRevision"] as? String, savedRevision)
        XCTAssertEqual(manager.getScriptPackage(packageName: packageName).readMainFile().0, updatedSource)

        var sessionRequest = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/session")!)
        sessionRequest.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        let (sessionData, sessionResponse) = try await URLSession.shared.data(for: sessionRequest)
        XCTAssertEqual((sessionResponse as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertEqual((try JSONSerialization.jsonObject(with: sessionData) as? [String: Any])?["connected"] as? Bool, true)

        sessionRequest.httpMethod = "DELETE"
        let (_, deleteResponse) = try await URLSession.shared.data(for: sessionRequest)
        XCTAssertEqual((deleteResponse as? HTTPURLResponse)?.statusCode, 200)

        sessionRequest.httpMethod = "GET"
        let (_, expiredResponse) = try await URLSession.shared.data(for: sessionRequest)
        XCTAssertEqual((expiredResponse as? HTTPURLResponse)?.statusCode, 401)
    }

    @MainActor func testPreviewSnapshotOnlyServesTheSelectedWidgetRevision() async throws {
        let firstWidget = "WebStudio-First"
        let secondWidget = "WebStudio-Second"
        for widget in [firstWidget, secondWidget] {
            XCTAssertTrue(manager.saveScript(packageName: widget, content: "const widget = <Text />;", imageCopyPath: nil).0)
        }

        let server = WebStudioServer(manager: manager)
        server.start()
        defer { server.stop() }
        let port = try await waitForPort(server)
        let baseURL = "http://127.0.0.1:\(port)/api/v1"

        func pair() async throws -> String {
            var request = URLRequest(url: URL(string: baseURL + "/pair")!)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["code": server.pairingCode])
            let (data, response) = try await URLSession.shared.data(for: request)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
            let result = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            return try XCTUnwrap(result["token"] as? String)
        }

        var token = try await pair()

        func request(_ path: String) -> URLRequest {
            var request = URLRequest(url: URL(string: baseURL + path)!)
            request.setValue(token, forHTTPHeaderField: "X-Studio-Token")
            return request
        }

        func selectWidget(_ widget: String) async throws -> Int {
            let (data, response) = try await URLSession.shared.data(for: request("/document?package=\(widget)&path=main.jsx"))
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
            let document = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let preview = try XCTUnwrap(document["preview"] as? [String: Any])
            XCTAssertEqual(preview["state"] as? String, "requested")
            XCTAssertEqual(preview["package"] as? String, widget)
            XCTAssertEqual(preview["path"] as? String, "main.jsx")
            return try XCTUnwrap(preview["sequence"] as? Int)
        }

        let firstRevision = try await selectWidget(firstWidget)
        let firstSnapshot = Data([1, 2, 3])
        server.updatePreviewSnapshot(firstSnapshot, revision: firstRevision)
        let (firstData, firstResponse) = try await URLSession.shared.data(for: request("/preview"))
        XCTAssertEqual((firstResponse as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertEqual((firstResponse as? HTTPURLResponse)?.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(firstData, firstSnapshot)

        let secondRevision = try await selectWidget(secondWidget)
        XCTAssertGreaterThan(secondRevision, firstRevision)
        let (_, pendingResponse) = try await URLSession.shared.data(for: request("/preview"))
        XCTAssertEqual((pendingResponse as? HTTPURLResponse)?.statusCode, 404)
        XCTAssertEqual((pendingResponse as? HTTPURLResponse)?.value(forHTTPHeaderField: "Cache-Control"), "no-store")

        let (sessionData, _) = try await URLSession.shared.data(for: request("/session"))
        let session = try XCTUnwrap(try JSONSerialization.jsonObject(with: sessionData) as? [String: Any])
        let pending = try XCTUnwrap(session["preview"] as? [String: Any])
        XCTAssertEqual(pending["package"] as? String, secondWidget)
        XCTAssertEqual(pending["sequence"] as? Int, secondRevision)
        XCTAssertEqual(pending["snapshotSequence"] as? Int, 0)

        server.updatePreviewSnapshot(firstSnapshot, revision: firstRevision)
        let (_, afterStaleUpdate) = try await URLSession.shared.data(for: request("/preview?revision=\(secondRevision)"))
        XCTAssertEqual((afterStaleUpdate as? HTTPURLResponse)?.statusCode, 404)

        let secondSnapshot = Data([4, 5, 6])
        server.updatePreviewSnapshot(secondSnapshot, revision: secondRevision)
        let (secondData, secondResponse) = try await URLSession.shared.data(for: request("/preview?revision=\(secondRevision)"))
        XCTAssertEqual((secondResponse as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertEqual(secondResponse.mimeType, "image/png")
        XCTAssertEqual(secondData, secondSnapshot)

        let (_, staleResponse) = try await URLSession.shared.data(for: request("/preview?revision=\(firstRevision)"))
        XCTAssertEqual((staleResponse as? HTTPURLResponse)?.statusCode, 404)

        let (eventsData, _) = try await URLSession.shared.data(for: request("/events?after=0"))
        let eventObject = try XCTUnwrap(try JSONSerialization.jsonObject(with: eventsData) as? [String: Any])
        let events = try XCTUnwrap(eventObject["events"] as? [[String: Any]])
        let snapshotRevisions = events.filter { $0["type"] as? String == "preview.snapshot" }.compactMap {
            ($0["payload"] as? [String: Any])?["previewRevision"] as? Int
        }
        XCTAssertEqual(snapshotRevisions, [firstRevision, secondRevision])

        XCTAssertEqual(server.connectedClientCount, 1)
        var disconnect = request("/session")
        disconnect.httpMethod = "DELETE"
        let (_, disconnectResponse) = try await URLSession.shared.data(for: disconnect)
        XCTAssertEqual((disconnectResponse as? HTTPURLResponse)?.statusCode, 200)
        for _ in 0..<100 {
            if server.connectedClientCount == 0 { break }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(server.connectedClientCount, 0)

        token = try await pair()
        let (_, previousSessionSnapshot) = try await URLSession.shared.data(for: request("/preview"))
        XCTAssertEqual((previousSessionSnapshot as? HTTPURLResponse)?.statusCode, 404)
        let nextSessionRevision = try await selectWidget(firstWidget)
        XCTAssertGreaterThan(nextSessionRevision, secondRevision)

        server.updatePreviewSnapshot(secondSnapshot, revision: secondRevision)
        let (_, afterPreviousSessionUpdate) = try await URLSession.shared.data(for: request("/preview"))
        XCTAssertEqual((afterPreviousSessionUpdate as? HTTPURLResponse)?.statusCode, 404)
    }

    func testSessionLeaseReleasesClosedBrowser() async throws {
        let server = WebStudioServer(sessionLease: 0.25, manager: manager)
        await MainActor.run { server.start() }
        let port = try await waitForPort(server)
        defer { server.stop() }

        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/pair")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["code": server.pairingCode])
        let (data, _) = try await URLSession.shared.data(for: request)
        let token = try XCTUnwrap((try JSONSerialization.jsonObject(with: data) as? [String: Any])?["token"] as? String)

        try await Task.sleep(nanoseconds: 700_000_000)
        var session = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/session")!)
        session.setValue(token, forHTTPHeaderField: "X-Studio-Token")
        let (_, response) = try await URLSession.shared.data(for: session)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 401)
        XCTAssertEqual(server.connectedClientCount, 0)
    }

    func testHTTPServerRejectsOversizedRequestAndStaysAvailable() async throws {
        let server = WebStudioServer(sessionLease: 5, manager: manager)
        await MainActor.run { server.start() }
        let port = try await waitForPort(server)
        defer { server.stop() }

        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/api/v1/pair")!)
        request.httpMethod = "POST"
        request.httpBody = Data(repeating: 65, count: 2 * 1024 * 1024 + 1)
        let (_, response) = try await URLSession.shared.data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 413)

        let (_, indexResponse) = try await URLSession.shared.data(from: URL(string: "http://127.0.0.1:\(port)/")!)
        XCTAssertEqual((indexResponse as? HTTPURLResponse)?.statusCode, 200)
    }

    private func waitForPort(_ server: WebStudioServer) async throws -> UInt16 {
        for _ in 0..<100 {
            let port = await MainActor.run { server.port }
            if port != 0 { return port }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        let diagnostics = await MainActor.run { server.diagnosticReport }
        XCTFail("Web Studio listener did not become ready: \(diagnostics)")
        throw URLError(.cannotConnectToHost)
    }
}
