# Gesture Reporting Mode (DEC private mode 2035), version 0

An in-band protocol for delivering trackpad gestures from a terminal
emulator to terminal applications, modeled on SGR mouse reporting.
Implemented by the ghostty fork at github.com/pszypowicz/ghostty
(encoder) and this tmux fork (decoder, dispatch, forwarding).

Status: experimental. The mode number and encoding may change until
another project adopts the protocol.

## Mode

- `CSI ? 2035 h` - enable gesture reporting.
- `CSI ? 2035 l` - disable gesture reporting (default).
- `CSI ? 2035 $ p` (DECRQM) - report support: `CSI ? 2035 ; Ps $ y`
  with `Ps` 1 (set) or 2 (reset). Terminals without the extension
  answer 0 (not recognized), which is the discovery mechanism.

The mode number 2035 is unclaimed in the community DEC mode registry
at the time of writing (2026-2031, 2048, 2500+ are taken).

## Events

While the mode is set, the terminal reports each gesture as:

    CSI < type ; fingers ; phase ; x ; y ; mag G

- `type`:
  - 1 swipe left
  - 2 swipe right
  - 3 swipe up
  - 4 swipe down
  - 5 pinch
  - 6 smart-magnify (two-finger double-tap)
  - 7 rotate
  - 8 force-click
- `fingers`: number of fingers, 0 if not applicable.
- `phase`: 0 discrete. Values 1-4 (begin, changed, end, canceled)
  are reserved for a future continuous-event revision; version 0
  emitters send only 0.
- `x ; y`: 1-based cell coordinates of the pointer, `0 ; 0` when
  unknown. Coordinates follow the SGR mouse convention.
- `mag`: signed integer magnitude. For pinch, the number of discrete
  steps (negative = pinch in, positive = pinch out; emitters step a
  continuous pinch into units). For rotate, degrees x1000. 0 for
  gestures without a magnitude.

Version 0 semantics: every event is discrete and self-contained. One
event is one action. Emitters must coalesce continuous gestures into
discrete events (e.g. pinch steps) rather than streaming phases.

## Emitter (terminal) requirements

- Never emit events while the mode is reset.
- Reset the mode on terminal reset (RIS / DECSTR).
- Gestures with a modifier held that the terminal maps to a local
  binding, and gestures explicitly configured as terminal-side
  (`force:` bindings in ghostty), are handled locally and not
  reported. All other recognized gestures are reported while the mode
  is set, taking precedence over terminal-local gesture bindings.

## Consumer (application) requirements

- Enable the mode only after confirming support via DECRQM, or
  unconditionally if garbage input on unsupported terminals is
  acceptable (it is not: unrecognized CSI leaks as keystrokes in some
  consumers, including unpatched tmux).
- Disable the mode on exit, including signal-driven exit paths, as
  with mouse modes.

## Multiplexer behavior (this tmux fork)

- tmux decodes events from the client tty into gesture key codes
  (`Swipe2Left`, `PinchIn`, `SmartMagnify`, ...) dispatched through
  key-binding tables and window modes; see tmux.1.
- tmux enables the mode on capable client terminals when the
  `gestures` session option is on. Capability comes from terminal
  features (`terminal-features "*:gestures"` or automatic detection).
- A pane application may itself set mode 2035 on the pane pty. tmux
  then forwards the events that target the pane and that no key binding
  takes, or all of them when the `gestures` option is off. It also
  answers DECRQM for nested consumers.
- tmux rebuilds a forwarded event from its key. `x ; y` is relative to
  the pane, a pinch has magnitude -1 or 1, and `fingers` is 2 except
  for three- and four-finger swipes.
- tmux has no key for rotate, so it discards that event.
