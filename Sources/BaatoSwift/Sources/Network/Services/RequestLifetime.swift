//
//  RequestLifetime.swift
//
//  Keeps one request's subscription alive exactly until it completes.
//

import Foundation
import Combine

@available(iOS 13.0, *)
@available(macOS 10.15, *)
extension Publisher {
    /// Subscribes and holds the subscription until the publisher completes, then releases it.
    ///
    /// Replaces two patterns the services used on their shared singletons:
    /// * `self.cancellable = …sink`: one property for every request, so a second request
    ///   released (and so cancelled) the first one still in flight, whose callback never fired.
    /// * `.store(in: &bag)`: a set that was never emptied, so it grew by one subscription per
    ///   request for the life of the app and kept alive whatever the caller's callbacks
    ///   captured (a whole screen, if they captured `self`).
    func sinkUntilCompletion(receiveCompletion: @escaping (Subscribers.Completion<Failure>) -> Void,
                             receiveValue: @escaping (Output) -> Void) {
        let holder = SubscriptionHolder()
        let cancellable = sink(receiveCompletion: { completion in
            receiveCompletion(completion)
            holder.release()
        }, receiveValue: receiveValue)
        holder.hold(cancellable)
    }
}

/// Owns one subscription until `release()`. The subscription's completion closure owns the
/// holder, so the pair stays alive while the request runs and is freed when it completes.
@available(iOS 13.0, *)
@available(macOS 10.15, *)
private final class SubscriptionHolder {
    private let lock = NSLock()
    private var cancellable: AnyCancellable?
    private var isCompleted = false

    func hold(_ cancellable: AnyCancellable) {
        lock.lock()
        defer { lock.unlock() }
        // A publisher can complete synchronously inside `sink`, before this runs.
        guard !isCompleted else { return }
        self.cancellable = cancellable
    }

    func release() {
        lock.lock()
        let finished = cancellable
        cancellable = nil
        isCompleted = true
        lock.unlock()
        // Dropped outside the lock: releasing an AnyCancellable calls `cancel()`.
        _ = finished
    }
}
