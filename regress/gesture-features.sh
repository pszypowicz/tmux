#!/bin/sh

# Tests that an extended device attributes (XDA) reply naming ghostty
# grants the gestures terminal feature, that a reply naming another
# terminal does not, and that the gesture reporting enable sequence is
# sent once the feature arrives.
#
# The client runs under script(1), so its terminal receives only the
# reply written here. A client nested in a tmux pane would get the outer
# tmux's own XDA reply first.

PATH=/bin:/usr/bin
TERM=screen

[ -z "$TEST_TMUX" ] && TEST_TMUX=$(readlink -f ../tmux)
TMUX="$TEST_TMUX -LtestA$$ -f/dev/null"

OUT=$(mktemp)
HOLD=$(mktemp)

# stop
#
# Kill the server and wait for the client and the process feeding its
# terminal, which runs until $HOLD is removed.
stop()
{
	rm -f "$HOLD"
	$TMUX kill-server 2>/dev/null
	wait
}
trap 'stop; rm -f "$OUT"' 0 1 15

fail()
{
	echo "$1"
	exit 1
}

# script(1) takes the command as arguments on BSD and with -c on
# util-linux. The BSD one fails if its input is a socket.
if script -q /dev/null true </dev/null >/dev/null 2>&1; then
	run_script()
	{
		script -q /dev/null "$@"
	}
else
	run_script()
	{
		script -qec "$*" /dev/null
	}
fi

# attach REPLY
#
# Start a server with one session and attach a VT100-like client whose
# terminal sends REPLY one second later. The client output goes to $OUT.
attach()
{
	stop
	: >"$HOLD"
	$TMUX new-session -d -s test -x 80 -y 24 'sleep 60' || exit 1
	(
		sleep 1
		printf '%s' "$1"
		while [ -f "$HOLD" ]; do sleep 0.1; done
	) |
	    run_script env -i PATH=/bin:/usr/bin TERM=xterm-256color \
	    $TMUX attach -t test >"$OUT" 2>&1 &
}

# wait_termtype TYPE
#
# Wait until the attached client reports TYPE as its terminal type.
wait_termtype()
{
	n=0
	while [ "$n" -lt 50 ]; do
		type=$($TMUX list-clients -F '#{client_termtype}' 2>/dev/null)
		[ "$type" = "$1" ] && return
		sleep 0.1
		n=$((n + 1))
	done
	fail "client terminal type is '$type', expected '$1'"
}

# has_feature
#
# Succeed if the attached client has the gestures feature.
has_feature()
{
	features=$($TMUX list-clients -F '#{client_termfeatures}')
	case ",$features," in
	*,gestures,*) return 0 ;;
	esac
	return 1
}

# last_change
#
# Print the last sequence in the client output that turns gesture
# reporting on or off, or nothing if there is none.
last_change()
{
	grep -ao '\[?2035[hl]' "$OUT" | tail -1
}

# reporting_on
#
# Succeed if the client output leaves gesture reporting on.
reporting_on()
{
	n=0
	while [ "$n" -lt 50 ] && [ "$(last_change)" != '[?2035h' ]; do
		sleep 0.1
		n=$((n + 1))
	done
	sleep 0.5
	[ "$(last_change)" = '[?2035h' ]
}

attach "$(printf '\033P>|ghostty 1.4.0\033\\')"
wait_termtype 'ghostty 1.4.0'
has_feature || fail "ghostty is missing the gestures feature"
reporting_on || fail "gesture reporting not enabled for ghostty"

attach "$(printf '\033P>|Rio 0.2.0\033\\')"
wait_termtype 'Rio 0.2.0'
has_feature && fail "Rio has the gestures feature"
sleep 0.5
[ -z "$(last_change)" ] || fail "gesture reporting enabled for Rio"

exit 0
