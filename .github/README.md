# About this fork

This is my personal build of [tmux](https://github.com/tmux/tmux) with
trackpad gesture support. It decodes gesture reporting mode (DEC private mode
2035), an in-band protocol in which the terminal reports trackpad gestures as
escape sequences, and turns swipes, pinches, smart magnify and force click into
bindable keys. The emitting side is my
[Ghostty fork](https://github.com/pszypowicz/ghostty), and the wire format is
specified in [PROTOCOL-GESTURES.md](../PROTOCOL-GESTURES.md) at the root of
this repository.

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
- Forwarding for pane applications that enable mode 2035 themselves. They
  receive the gestures that have no binding, or all gestures when the
  `gestures` option is off, with positions relative to the pane.

My Ghostty fork keeps two-finger vertical swipes for scrolling and does not
report force click, so `Swipe2Up`, `Swipe2Down` and `ForceClick` only work in
another terminal that sends them.

The details are documented in the GESTURE SUPPORT section of the `tmux.1` man
page.

## Installing with Homebrew

```sh
brew install pszypowicz/tap/tmux-gestures
```

The formula builds this fork from source and conflicts with core `tmux`,
because both install the same binary.

The upstream readme follows below.

---

# Welcome to tmux!

tmux is a terminal multiplexer: it enables a number of terminals to be created,
accessed, and controlled from a single screen. tmux may be detached from a
screen and continue running in the background, then later reattached.

This release runs on OpenBSD, FreeBSD, NetBSD, Linux, macOS and Solaris.

## Dependencies

tmux depends on [libevent](https://libevent.org) 2.x, available from [this
page](https://github.com/libevent/libevent/releases/latest).

It also depends on [ncurses](https://www.gnu.org/software/ncurses/), available
from [this page](https://invisible-mirror.net/archives/ncurses/).

To build tmux, a C compiler (for example gcc or clang), make, pkg-config and a
suitable yacc (yacc or bison) are needed.

## Installation

### Binary packages

Some platforms provide binary packages for tmux, although these are sometimes
out of date. Examples are listed on
[this page](https://github.com/tmux/tmux/wiki/Installing).

### From release tarball

To build and install tmux from a release tarball, use:

~~~bash
./configure && make
sudo make install
~~~

tmux can use the utempter library to update utmp(5), if it is installed - run
configure with `--enable-utempter` to enable this.

For more detailed instructions on building and installing tmux, see
[this page](https://github.com/tmux/tmux/wiki/Installing).

### From version control

To get and build the latest from version control - note that this requires
`autoconf`, `automake` and `pkg-config`:

~~~bash
git clone https://github.com/tmux/tmux.git
cd tmux
sh autogen.sh
./configure && make
~~~

## Contributing

Bug reports, feature suggestions and especially code contributions are most
welcome. Please send by email to:

tmux-users@googlegroups.com

Or open a GitHub issue or pull request. **Please read [this
document](CONTRIBUTING.md) before opening an issue.**

There is [a list of suggestions for contributions](https://github.com/tmux/tmux/wiki/Contributing).
Please feel free to ask on the mailing list if you're thinking of working on something or need
further information.

## Documentation

For documentation on using tmux, see the tmux.1 manpage. View it from the
source tree with:

~~~bash
nroff -mdoc tmux.1|less
~~~

A small example configuration is in `example_tmux.conf`.

And a bash(1) completion file at:

https://github.com/scop/bash-completion/blob/main/completions-core/tmux.bash

For debugging, run tmux with `-v` or `-vv` to generate server and client log
files in the current directory.

## Support

The tmux mailing list for general discussion and bug reports is:

https://groups.google.com/forum/#!forum/tmux-users

Subscribe by sending an email to:

tmux-users+subscribe@googlegroups.com
