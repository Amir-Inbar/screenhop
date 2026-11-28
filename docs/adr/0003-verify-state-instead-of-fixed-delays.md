# ADR 0003: Verify each Full Screen step by polling state, with bounded timeouts

- **Status:** Accepted
- **Date:** 2026-11-14

## Context

Moving a native Full Screen window is a sequence of asynchronous transitions:
exit Full Screen, move the window, enter Full Screen. Their timing varies by app,
by machine and by animation settings. The usual shortcut is a fixed `sleep`
between steps. If it's too short, the move silently fails. If it's too long,
the app feels slow. Either way, the app ends up claiming a success it never
checked.

## Decision

Every step waits on **observed state**, polled every 50 ms with an explicit
timeout (`MoveTimeouts`):

- Exit Full Screen: wait until `AXFullScreen` reads false **and** the frame is
  unchanged for 150 ms (3 s timeout).
- Move: wait until the frame lands on the target display (1.5 s).
- Enter Full Screen: wait until `AXFullScreen` reads true on the target
  (4 s, one retry).

If a step fails after Full Screen was exited, ScreenHop puts the window back
into Full Screen where it is. It reports both the failure and the result of
that recovery. `MoveCoordinator` drops new requests while a move is running.

## Consequences

- Fast apps finish quickly, and slow apps get time without a global worst-case
  delay.
- Failures are specific (`fullScreenExitTimedOut`, `moveNotVerified`, …)
  instead of a window stuck in the wrong state.
- Polling costs a little CPU during a move (a few dozen AX reads). Moves last
  well under a second.
- The timeouts are tuning constants based on our own testing. Unusual apps
  may need them adjusted.
