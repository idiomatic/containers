# Load site.env and NETWORK.env ($1), check them, and derive the rest:
# SUBNET, ADDR, and PORT; REMOTE on a site tunnel. Sourced by the justfile.
die() { echo "$1.env: $2" >&2; exit 1; }
num() { case $2 in '' | *[!0-9]*) return 1 ;; esac; [ "$2" -ge 1 ] && [ "$2" -le 254 ]; }

[ -r site.env ] || { echo "no site.env: run just site N" >&2; exit 1; }
. ./site.env
num SITE "${SITE:-}" || die site "SITE must be 1-254"
[ -r "$1.env" ] || { echo "no $1.env: copy example.env, or run just import" >&2; exit 1; }
. "./$1.env"

case ${RANGE:-} in 10.*) num RANGE "${RANGE#10.}" || die "$1" "RANGE must be 10.N, N 1-254" ;; *) die "$1" "RANGE must be 10.N" ;; esac
[ -n "${PEER_KEY:-}" ] || die "$1" "PEER_KEY is empty"
SUBNET=$RANGE.$SITE.0/24
ADDR=$RANGE.$SITE.2
PORT=$((51570 + ${RANGE#10.}))
if [ -n "${ADDRESS:-}" ]; then
	[ -n "${DNS:-}" ] && [ -n "${PEER_ENDPOINT:-}" ] || die "$1" "run just import again"
	REMOTE=
else
	num PEER_SITE "${PEER_SITE:-}" || die "$1" "PEER_SITE must be 1-254"
	[ "$PEER_SITE" != "$SITE" ] || die "$1" "PEER_SITE is this site"
	REMOTE=$RANGE.$PEER_SITE.0/24
	case ${PEER_ENDPOINT:-} in '' | *:*) ;; *) PEER_ENDPOINT=$PEER_ENDPOINT:$PORT ;; esac
fi
