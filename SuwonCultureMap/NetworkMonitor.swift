//
//  NetworkMonitor.swift
//  SuwonCultureMap
//
//  인터넷 연결이 돌아왔는지 지켜본다 — 오프라인 화면에서 자동으로 다시 열기 위해.
//

import Network
import Observation

@MainActor
@Observable
final class NetworkMonitor {
    /// 지금 인터넷에 나갈 수 있는지
    private(set) var isConnected = true

    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in self?.isConnected = connected }
        }
        monitor.start(queue: DispatchQueue(label: "NetworkMonitor"))
    }

    deinit {
        monitor.cancel()
    }
}
