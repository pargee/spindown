import Foundation
import UIKit

// MARK: - Types

enum DeltaType: String {
    case life
    case poison
    case commander
}

struct BufferedDelta {
    let playerId: String
    let type: DeltaType
    let dealerId: String?
    var delta: Int
    let snapshotBefore: Int
}

struct FlushPayload {
    let playerId: String
    let type: DeltaType
    let dealerId: String?
    let totalDelta: Int
    let snapshotBefore: Int
}

typealias BufferKey = String

// MARK: - AggregationBuffer

/// Client-side buffer that accumulates deltas per player/type key.
/// Flushes after timeout (default 1.5s) of inactivity OR on app background.
///
/// Port of the web app's useAggregationBuffer.ts
@MainActor
@Observable
final class AggregationBuffer {
    private var buffer: [BufferKey: BufferedDelta] = [:]
    private var flushTasks: [BufferKey: Task<Void, Never>] = [:]
    private let flushTimeout: TimeInterval
    private let onFlush: (FlushPayload) async -> Void
    private var backgroundObserver: Any?

    init(
        flushTimeout: TimeInterval = AppConstants.aggregationBufferTimeout,
        onFlush: @escaping (FlushPayload) async -> Void
    ) {
        self.flushTimeout = flushTimeout
        self.onFlush = onFlush
        observeAppBackground()
    }

    /// Call this to clean up when the buffer is no longer needed.
    func tearDown() {
        if let observer = backgroundObserver {
            NotificationCenter.default.removeObserver(observer)
            backgroundObserver = nil
        }
        for task in flushTasks.values {
            task.cancel()
        }
        flushTasks.removeAll()
        buffer.removeAll()
    }

    // MARK: - Public API

    /// Queue a delta change. Accumulates with existing buffered delta for the same key.
    /// Resets/starts the flush timer for this key.
    func addDelta(
        playerId: String,
        type: DeltaType,
        delta: Int,
        currentValue: Int,
        dealerId: String? = nil
    ) {
        let key = makeKey(playerId: playerId, type: type, dealerId: dealerId)

        if var existing = buffer[key] {
            // Accumulate delta, keep original snapshot
            existing.delta += delta
            buffer[key] = existing
        } else {
            // New entry - capture snapshot before any changes
            buffer[key] = BufferedDelta(
                playerId: playerId,
                type: type,
                dealerId: dealerId,
                delta: delta,
                snapshotBefore: currentValue
            )
        }

        // Reset timeout for this key
        flushTasks[key]?.cancel()
        flushTasks[key] = Task {
            try? await Task.sleep(for: .seconds(flushTimeout))
            guard !Task.isCancelled else { return }
            // Spawn a separate task so the flush network call
            // isn't cancelled if a new delta cancels this timer
            Task { await self.flushKey(key) }
        }
    }

    /// Get the current buffered (pending) delta for a key.
    func getBufferedDelta(
        playerId: String,
        type: DeltaType,
        dealerId: String? = nil
    ) -> Int {
        let key = makeKey(playerId: playerId, type: type, dealerId: dealerId)
        return buffer[key]?.delta ?? 0
    }

    /// Check if there's a pending flush for a key.
    func hasPending(
        playerId: String,
        type: DeltaType,
        dealerId: String? = nil
    ) -> Bool {
        let key = makeKey(playerId: playerId, type: type, dealerId: dealerId)
        return buffer[key] != nil
    }

    /// Flush all pending deltas to the server.
    /// Call before end game, undo, monarch/initiative toggles, etc.
    func flushAll() async {
        // Cancel pending timers so they don't double-flush
        for task in flushTasks.values { task.cancel() }
        flushTasks.removeAll()

        let keys = Array(buffer.keys)
        for key in keys {
            await flushKey(key)
        }
    }

    /// Flush a specific key.
    func flushKey(_ key: BufferKey) async {
        guard let entry = buffer[key], entry.delta != 0 else {
            buffer.removeValue(forKey: key)
            flushTasks.removeValue(forKey: key)
            return
        }

        // Remove from buffer before async flush
        buffer.removeValue(forKey: key)
        flushTasks.removeValue(forKey: key)

        // Call flush callback
        await onFlush(FlushPayload(
            playerId: entry.playerId,
            type: entry.type,
            dealerId: entry.dealerId,
            totalDelta: entry.delta,
            snapshotBefore: entry.snapshotBefore
        ))
    }

    /// Discard all pending deltas without flushing (for undo).
    func clearAll() {
        for task in flushTasks.values {
            task.cancel()
        }
        flushTasks.removeAll()
        buffer.removeAll()
    }

    // MARK: - Private

    private func makeKey(playerId: String, type: DeltaType, dealerId: String?) -> BufferKey {
        if type == .commander, let dealerId {
            return "\(playerId):commander:\(dealerId)"
        }
        return "\(playerId):\(type.rawValue)"
    }

    private func observeAppBackground() {
        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                await self.flushAll()
            }
        }
    }
}
