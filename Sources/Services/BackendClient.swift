import Foundation

struct HealthCheckResponseDTO: Codable, Sendable {
    let status: String
    let service: String?
    let version: String?
    let uptimeSeconds: UInt64?
    let db: String?

    enum CodingKeys: String, CodingKey {
        case status
        case service
        case version
        case uptimeSeconds = "uptime_seconds"
        case db
    }
}

enum BackendClientError: Error, LocalizedError {
    case missingConfiguration
    case invalidResponse
    case httpError(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingConfiguration:
            return "Missing BACKEND_BASE_URL or WATCH_API_TOKEN"
        case .invalidResponse:
            return "Invalid server response"
        case .httpError(let code, let body):
            return "HTTP \(code): \(body)"
        }
    }
}

final class BackendClient: Sendable {
    static let shared = BackendClient()

    private let baseURL: URL?
    private let apiToken: String?
    private let session: URLSession

    init(
        baseURL: URL? = nil,
        apiToken: String? = nil,
        session: URLSession = .shared
    ) {
        let info = Bundle.main.infoDictionary
        let resolvedBase = baseURL ?? (info?["BACKEND_BASE_URL"] as? String).flatMap(URL.init(string:))
        let resolvedToken = apiToken ?? (info?["WATCH_API_TOKEN"] as? String)
        self.baseURL = resolvedBase
        self.apiToken = resolvedToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.session = session
    }

    func checkHealth() async throws -> HealthCheckResponseDTO {
        guard let baseURL else { throw BackendClientError.missingConfiguration }
        let url = baseURL.appendingPathComponent("health")
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 10

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BackendClientError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw BackendClientError.httpError(http.statusCode, text)
        }
        return try JSONDecoder().decode(HealthCheckResponseDTO.self, from: data)
    }

    func syncBatch(_ payload: BatchSyncRequestDTO) async throws -> BatchSyncResponseDTO {
        guard let baseURL, let apiToken, !apiToken.isEmpty else {
            throw BackendClientError.missingConfiguration
        }

        let url = baseURL.appendingPathComponent("api/v1/sync/batch")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 20

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        req.httpBody = try encoder.encode(payload)

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BackendClientError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw BackendClientError.httpError(http.statusCode, text)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BatchSyncResponseDTO.self, from: data)
    }

    func fetchSnapshot(days: Int = 30) async throws -> SyncSnapshotResponseDTO {
        guard let baseURL, let apiToken, !apiToken.isEmpty else {
            throw BackendClientError.missingConfiguration
        }

        var components = URLComponents(
            url: baseURL.appendingPathComponent("api/v1/sync/snapshot"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [URLQueryItem(name: "days", value: "\(days)")]
        guard let url = components?.url else {
            throw BackendClientError.missingConfiguration
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 20

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BackendClientError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw BackendClientError.httpError(http.statusCode, text)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SyncSnapshotResponseDTO.self, from: data)
    }

    func parseFoodAudio(
        clientId: UUID,
        recordedAt: Date,
        audioData: Data,
        timezone: String = TimeZone.current.identifier
    ) async throws -> FoodParseResponseDTO {
        guard let baseURL, let apiToken, !apiToken.isEmpty else {
            throw BackendClientError.missingConfiguration
        }

        let url = baseURL.appendingPathComponent("api/v1/food/parse")
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 45

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        var body = Data()
        func appendField(_ name: String, value: String) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }

        appendField("client_id", value: clientId.uuidString)
        appendField("recorded_at", value: iso.string(from: recordedAt))
        appendField("timezone", value: timezone)

        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"audio\"; filename=\"meal.m4a\"\r\n".utf8))
        body.append(Data("Content-Type: audio/mp4\r\n\r\n".utf8))
        body.append(audioData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        req.httpBody = body

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BackendClientError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw BackendClientError.httpError(http.statusCode, text)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(FoodParseResponseDTO.self, from: data)
    }
}
