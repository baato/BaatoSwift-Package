import XCTest
import Combine
@testable import BaatoSwift

@available(iOS 13.0, *)
@available(macOS 10.15, *)
final class RequestLifetimeTests: XCTestCase {

    func testOverlappingRequestsBothDeliver() {
        // Arrange: two requests in flight at once, as with fast typing in search.
        let first = PassthroughSubject<Int, Never>()
        let second = PassthroughSubject<Int, Never>()
        var received: [Int] = []

        // Act
        first.sinkUntilCompletion(receiveCompletion: { _ in }, receiveValue: { received.append($0) })
        second.sinkUntilCompletion(receiveCompletion: { _ in }, receiveValue: { received.append($0) })
        second.send(2)
        second.send(completion: .finished)
        first.send(1)
        first.send(completion: .finished)

        // Assert: the second request did not cancel the first.
        XCTAssertEqual(received, [2, 1])
    }

    func testCallbackCapturesAreReleasedAfterCompletion() {
        // Arrange
        final class Screen {}
        var screen: Screen? = Screen()
        weak var weakScreen = screen
        let request = PassthroughSubject<Int, Never>()

        // Act: the callbacks capture the screen strongly, as app code often does.
        request.sinkUntilCompletion(receiveCompletion: { [screen] _ in _ = screen },
                                    receiveValue: { [screen] _ in _ = screen })
        screen = nil
        XCTAssertNotNil(weakScreen, "kept alive while the request runs")
        request.send(completion: .finished)

        // Assert: nothing holds the screen once the request has completed.
        XCTAssertNil(weakScreen)
    }

    func testSynchronousCompletionIsNotRetained() {
        // Arrange
        final class Screen {}
        var screen: Screen? = Screen()
        weak var weakScreen = screen

        // Act: `Just` completes inside `sink`, before the holder receives the subscription.
        Just(1).sinkUntilCompletion(receiveCompletion: { [screen] _ in _ = screen },
                                    receiveValue: { _ in })
        screen = nil

        // Assert
        XCTAssertNil(weakScreen)
    }
}
