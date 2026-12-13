import AppKit
import CoreGraphics
import Testing
@testable import CodexBar

@MainActor
struct ProviderSwitcherEventPeekGateTests {
    @Test
    func `first check always peeks`() {
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyDown],
            counterProvider: { _ in 7 },
            now: { clock.time })
        #expect(gate.shouldPeek())
    }

    @Test
    func `unchanged counters skip the peek`() {
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyDown, .leftMouseDown],
            counterProvider: { _ in 7 },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
        #expect(!gate.shouldPeek())
    }

    @Test
    func `any advanced counter re-enables the peek`() {
        var keyDownCount: UInt32 = 1
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyDown, .leftMouseDown],
            counterProvider: { type in type == .keyDown ? keyDownCount : 3 },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
        keyDownCount += 1
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
    }

    @Test
    func `counter change keeps one follow up peek for AppKit queue delivery`() {
        var keyDownCount: UInt32 = 1
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyDown],
            counterProvider: { _ in keyDownCount },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())

        keyDownCount += 1
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
    }

    @Test
    func `queued unhandled event burst keeps peeking until the queue is empty`() throws {
        var eventCount: UInt32 = 1
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyUp],
            counterProvider: { _ in eventCount },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())

        eventCount += 3
        #expect(gate.shouldPeek())
        try gate.observe(Self.keyEvent(type: .keyUp, keyCode: 124))
        #expect(gate.shouldPeek())
        try gate.observe(Self.keyEvent(type: .keyUp, keyCode: 124))
        #expect(gate.shouldPeek())
        try gate.observe(Self.keyEvent(type: .keyUp, keyCode: 124))
        #expect(gate.shouldPeek())

        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
    }

    @Test
    func `handled event keeps peeking for delayed sibling from same counter snapshot`() throws {
        var eventCount: UInt32 = 1
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyUp],
            counterProvider: { _ in eventCount },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())

        eventCount += 2
        #expect(gate.shouldPeek())
        try gate.observe(Self.keyEvent(type: .keyUp, keyCode: 124))
        gate.observeQueueEmpty(afterFindingEvent: true)

        #expect(gate.shouldPeek())
        try gate.observe(Self.keyEvent(type: .keyUp, keyCode: 124))
        gate.observeQueueEmpty(afterFindingEvent: true)

        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
    }

    @Test
    func `held key keeps peeking for uncounted autorepeat events`() throws {
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyDown, .keyUp],
            counterProvider: { _ in 7 },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())

        try gate.observe(Self.keyEvent(type: .keyDown, keyCode: 124))
        #expect(gate.shouldPeek())
        #expect(gate.shouldPeek())

        try gate.observe(Self.keyEvent(type: .keyUp, keyCode: 124))
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
    }

    @Test
    func `counter change keeps peeking while AppKit is still queueing the event`() {
        // #5219: on macOS 27 a physical shortcut can reach AppKit's queue several run-loop
        // passes after WindowServer advances the key counter. Two empty peeks are not enough.
        var keyDownCount: UInt32 = 1
        let clock = ManualClock()
        let gate = ProviderSwitcherEventPeekGate(
            eventTypes: [.keyDown],
            counterProvider: { _ in keyDownCount },
            now: { clock.time })
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        #expect(gate.shouldPeek())
        gate.observeQueueEmpty(afterFindingEvent: false)
        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())

        keyDownCount += 1
        for _ in 0..<6 {
            #expect(gate.shouldPeek())
            gate.observeQueueEmpty(afterFindingEvent: false)
            clock.time += ProviderSwitcherEventPeekGate.queueCatchUpWindow / 10
        }
        #expect(gate.shouldPeek())

        clock.advance(past: ProviderSwitcherEventPeekGate.queueCatchUpWindow)
        #expect(!gate.shouldPeek())
        #expect(!gate.shouldPeek())
    }

    private static func keyEvent(type: NSEvent.EventType, keyCode: UInt16) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: type,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: keyCode))
    }
}

private final class ManualClock {
    var time: TimeInterval = 0

    func advance(past window: TimeInterval) {
        self.time += window + 0.001
    }
}
