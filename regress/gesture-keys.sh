#!/bin/sh

# Tests of gesture reporting input (PROTOCOL-GESTURES.md): decoding of
# \033[< ... G sequences into gesture keys, coexistence with SGR mouse
# input on the shared \033[< prefix, the gestures option gate, silent
# draining of malformed gestures, forwarding to opted-in panes, and the
# key-string round-trip for every gesture key name.
#
# The harness matches format-mouse.sh: an inner client attached inside a
# pane of an outer tmux server gives the inner server a genuine
# terminal, and raw sequences written to the outer pane arrive on the
# inner client's tty.

PATH=/bin:/usr/bin
TERM=screen

[ -z "$TEST_TMUX" ] && TEST_TMUX=$(readlink -f ../tmux)
TMUX="$TEST_TMUX -LtestA$$ -f/dev/null"
TMUX2="$TEST_TMUX -LtestB$$ -f/dev/null"

cleanup()
{
	$TMUX kill-server >/dev/null 2>&1
	$TMUX2 kill-server >/dev/null 2>&1
}
fail()
{
	echo "$1"
	cleanup
	exit 1
}

# inject SEQ
#
# Write a raw sequence to the outer pane holding the inner client.
inject()
{
	$TMUX2 send-keys -t "$OUTER" -l "$1" 2>/dev/null
	sleep 1
}

cleanup

# Inner session running cat, so any leaked input is visible in the pane.
$TMUX new-session -d -s gest -x 80 -y 24 'cat' || exit 1
$TMUX set -g mouse on
$TMUX bind -n Swipe2Left run-shell "$TMUX set -g @g swipe2left"
$TMUX bind -n PinchOut run-shell "$TMUX set -g @g pinchout"
$TMUX bind -n MouseDown1Pane run-shell "$TMUX set -g @m clicked"
sleep 1

# Attach a real client inside an outer tmux pane.
$TMUX2 new-session -d -x 80 -y 24 "$TMUX attach -t gest" || exit 1
sleep 1
OUTER=$($TMUX2 list-panes -F '#{pane_id}' | head -1)
[ -n "$OUTER" ] || fail "No outer pane."

# A gesture sequence fires the bound gesture key.
inject "$(printf '\033[<1;2;0;5;10;0G')"
[ "$($TMUX show -gv @g 2>/dev/null)" = "swipe2left" ] ||
	fail "Swipe2Left binding did not fire."

# Pinch direction comes from the magnitude sign.
inject "$(printf '\033[<5;2;0;0;0;1G')"
[ "$($TMUX show -gv @g 2>/dev/null)" = "pinchout" ] ||
	fail "PinchOut binding did not fire."

# A complete SGR mouse sequence must still parse: if the gesture parser
# ever returned partial for it, mouse input would stall into garbage.
inject "$(printf '\033[<0;3;1M\033[<0;3;1m')"
[ "$($TMUX show -gv @m 2>/dev/null)" = "clicked" ] ||
	fail "SGR mouse binding did not fire."

# Unknown gesture types and malformed gestures drain silently; nothing
# may leak into the pane as keystrokes.
inject "$(printf '\033[<9;2;0;0;0;0G')"
inject "$(printf '\033[<1;2;0;5G')"
C=$($TMUX capture-pane -p -t gest:0.0 | tr -d ' \n')
[ -z "$C" ] || fail "Gesture leaked into pane: $C"

# With the gestures option off an unbound-for-the-pane gesture neither
# fires bindings nor leaks.
$TMUX set -g @g cleared
$TMUX set -g gestures off
inject "$(printf '\033[<1;2;0;5;10;0G')"
[ "$($TMUX show -gv @g 2>/dev/null)" = "cleared" ] ||
	fail "Binding fired with gestures off."
C=$($TMUX capture-pane -p -t gest:0.0 | tr -d ' \n')
[ -z "$C" ] || fail "Gesture leaked into pane with gestures off: $C"
$TMUX set -g gestures on

# send-keys injects into the pane, bypassing bindings like any other
# key: into a pane without gesture reporting it is silently dropped.
$TMUX set -g @g cleared
$TMUX send-keys -t gest:0.0 Swipe2Left
sleep 1
[ "$($TMUX show -gv @g 2>/dev/null)" = "cleared" ] ||
	fail "send-keys Swipe2Left unexpectedly fired a binding."
C=$($TMUX capture-pane -p -t gest:0.0 | tr -d ' \n')
[ -z "$C" ] || fail "send-keys gesture leaked into non-opted pane: $C"

# A pane that enabled gesture reporting receives forwarded gestures
# when the option is off.
$TMUX neww -t gest: -n fwd "sh -c 'printf \"\\033[?2035h\"; exec cat -v'"
sleep 1
$TMUX select-window -t gest:fwd
$TMUX set -g gestures off
sleep 1
inject "$(printf '\033[<2;2;0;5;10;0G')"
C=$($TMUX capture-pane -p -t gest:fwd | tr -d ' \n')
case "$C" in
*'^[[<2;2;0;'*G*) ;;
*) fail "Gesture was not forwarded to the opted-in pane: $C" ;;
esac
$TMUX set -g gestures on

# send-keys delivers a synthesized gesture to an opted-in pane.
sleep 1
$TMUX send-keys -t gest:fwd PinchIn
sleep 1
C=$($TMUX capture-pane -p -t gest:fwd | tr -d ' \n')
case "$C" in
*'^[[<5;2;0;0;0;-1G'*) ;;
*) fail "send-keys gesture was not delivered to the opted-in pane: $C" ;;
esac

# A pane that enabled gesture reporting lists it in pane_private_modes.
M=$($TMUX display -p -t gest:fwd '#{pane_private_modes}')
case ",$M," in
*,2035,*) ;;
*) fail "pane_private_modes does not list 2035: $M" ;;
esac

# A gesture over a dead pane waiting for a key fires its binding and
# leaves the pane in place.
$TMUX neww -t gest: -n dead "$TMUX wait-for dead-exit"
$TMUX set -p -t gest:dead remain-on-exit key
$TMUX wait-for -S dead-exit
n=0
while [ "$($TMUX display -p -t gest:dead '#{pane_dead}')" != 1 ]; do
	[ "$n" -lt 50 ] || fail "Pane did not die."
	sleep 0.1
	n=$((n + 1))
done
$TMUX set -g @g cleared
inject "$(printf '\033[<1;2;0;5;10;0G')"
[ "$($TMUX show -gv @g 2>/dev/null)" = "swipe2left" ] ||
	fail "Swipe2Left binding did not fire over a dead pane."
[ "$($TMUX display -p -t gest:dead '#{pane_dead}' 2>/dev/null)" = 1 ] ||
	fail "Gesture dismissed the dead pane."
$TMUX kill-window -t gest:dead

# A floating pane that captures all keys does not capture gestures, so
# they still reach their bindings.
$TMUX neww -t gest: -n cap 'cat'
P=$($TMUX new-pane -t gest:cap -O -K -P -F '#{pane_id}' 'cat') ||
	fail "new-pane -O -K failed."
sleep 1
[ "$($TMUX display -p -t gest:cap '#{pane_id}')" = "$P" ] ||
	fail "Capturing pane is not the active pane."
$TMUX set -g @g cleared
inject "$(printf '\033[<1;2;0;5;10;0G')"
[ "$($TMUX show -gv @g 2>/dev/null)" = "swipe2left" ] ||
	fail "Swipe2Left binding did not fire with a capturing pane."
$TMUX kill-window -t gest:cap

# Every gesture key name must round-trip through bind and list-keys.
for k in Swipe2Left Swipe2Right Swipe2Up Swipe2Down \
    Swipe3Left Swipe3Right Swipe3Up Swipe3Down \
    Swipe4Left Swipe4Right Swipe4Up Swipe4Down \
    PinchIn PinchOut SmartMagnify ForceClick; do
	$TMUX bind -n "$k" display-message ok 2>/dev/null ||
		fail "bind rejected $k"
	$TMUX list-keys -T root 2>/dev/null | grep -q "$k" ||
		fail "list-keys does not show $k"
	$TMUX unbind -n "$k" 2>/dev/null
done

cleanup
exit 0
