# About this fork

This is my personal build of [tmux](https://github.com/tmux/tmux) with
trackpad gesture support. It decodes gesture reporting mode (DEC private mode
2035), an in-band protocol in which the terminal reports trackpad gestures as
escape sequences, and turns each event into a bindable key. The emitting side
is my [Ghostty fork](https://github.com/pszypowicz/ghostty), and the wire
format is specified in [PROTOCOL-GESTURES.md](PROTOCOL-GESTURES.md) at the
root of this repository.

I proposed the protocol to upstream in
[tmux/tmux#5462](https://github.com/tmux/tmux/issues/5462). The maintainer
found the idea and the code reasonable on a first look, but wants to see the
protocol supported in more terminals before tmux adopts it, so the work lives
in this fork for now. I would like it to land upstream so the fork stops being
necessary, and until then I rebase it on top of every official release. The
gesture work is on the `feat/gestures` branch, and `master` tracks upstream.

## What it adds

- Gesture key names such as `Swipe2Left`, `Swipe3Up`, `Swipe4Right`,
  `PinchIn`, `PinchOut`, `SmartMagnify`, and `ForceClick`, usable in any
  key-binding table:

  ```
  bind-key -n Swipe3Left previous-window
  bind-key -n Swipe3Right next-window
  bind-key -n SmartMagnify resize-pane -Z
  ```

- A `gestures` session option (on by default) that enables the reporting mode
  on capable client terminals. Capability is detected automatically on my
  Ghostty fork and can be forced with `terminal-features "*:gestures"`.
- Built-in tree mode navigation, with two-finger vertical swipes moving the
  selection and smart magnify committing it.
- Forwarding for pane applications that enable mode 2035 themselves, so
  nested consumers receive the events verbatim.

The details are documented in the GESTURE SUPPORT section of the `tmux.1` man
page.

## Installing with Homebrew

```sh
brew install pszypowicz/tap/tmux-gestures
```

The formula builds this fork from source and conflicts with core `tmux`,
because both install the same binary.

The upstream readme is in [README](README).
