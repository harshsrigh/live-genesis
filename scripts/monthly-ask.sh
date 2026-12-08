#!/usr/bin/env bash
# The owner's monthly ask of the model answerers, without a person at the keyboard.
#
# Started once a month by the operating system's scheduler on the owner's own PC, installed and
# switched on by the owner (docs/SCHEDULED-ASK.md). Owner's decision of 5 December 2026.
#
# In order: one run at a time, once per month; the project on `main`, unchanged, brought up to date;
# a plain safety copy of the database; the free plan (--dry-run); the local models brought up to date
# (owner's decision of 7 December 2026); then the ask, with a ceiling.
#
# It stores answers. It never exports, approves or publishes anything: that is scripts/publish-month.sh,
# which the owner runs by hand. It makes no encrypted backup either: gpg must ask a person for the
# passphrase, and a passphrase is never stored.
#
# Settings (all optional): AOT_PYTHON, AOT_BACKUP_DIR, AOT_MAX_USD, XDG_STATE_HOME.
# Nothing here prints the environment, .env, a key or an endpoint's address. Do not add `set -x`.
set -u
unset LIVE_ALLOW_PAID_CALLS   # the switch for model calls is given to one command only, below

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)" || exit 1
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/answers-over-time"
BACKUPS="${AOT_BACKUP_DIR:-$HOME/answers-over-time-backups}"
MAX_USD="${AOT_MAX_USD:-0.01}"
MONTH="$(date +%Y-%m)"
TODAY="$(date +%Y-%m-%d)"
STAMP="$STATE/asked-$MONTH"
LOG="$STATE/monthly-ask.log"

mkdir -p "$STATE" || { echo "Stopped: the folder $STATE could not be made. Nothing was asked."; exit 1; }

say() { echo "$*"; echo "$*" >>"$LOG"; }
fail() { say "Stopped: $* No stamp was written. The details are in $LOG"; exit 1; }

echo "=== $(date '+%Y-%m-%d %H:%M:%S %Z') monthly ask ===" >>"$LOG"

exec 9>"$STATE/monthly-ask.lock"
flock -n 9 || fail "another monthly ask is running right now."

if [ -e "$STAMP" ]; then
    say "Nothing to do: the models were already asked in $MONTH (stamp: $STAMP)."
    exit 0
fi

cd "$REPO" || fail "the project folder could not be opened."
[ "$(git rev-parse --abbrev-ref HEAD 2>>"$LOG")" = "main" ] || fail "the project is not on the branch 'main'."
[ -z "$(git status --porcelain --untracked-files=no 2>>"$LOG")" ] || fail "the project has changed files that git has not saved yet."
git pull --ff-only >>"$LOG" 2>&1 || fail "the latest code could not be fetched (git pull --ff-only)."

if [ -n "${AOT_PYTHON:-}" ]; then PY="$AOT_PYTHON"
elif [ -x "$REPO/.venv/bin/python" ]; then PY="$REPO/.venv/bin/python"
else PY="python3"
fi

mkdir -p "$BACKUPS" || fail "the backup folder could not be made."
BACKUPS="$(cd "$BACKUPS" && pwd -P)" || fail "the backup folder could not be opened."
case "$BACKUPS/" in
    "$REPO"/*) fail "the backup folder is inside the project. Name one outside it (AOT_BACKUP_DIR)." ;;
esac
COPY="$BACKUPS/before-ask-$TODAY.db"
[ ! -e "$COPY" ] || COPY="$BACKUPS/before-ask-$TODAY-$(date +%H%M%S).db"   # the backup command never overwrites
"$PY" -m live_genesis.cli backup "$COPY" >>"$LOG" 2>&1 || fail "the safety copy of the database could not be made."

PLAN="$STATE/last-plan.txt"
"$PY" -m live_genesis.cli archive-chatbot-ask --dry-run >"$PLAN" 2>&1
STATUS=$?
cat "$PLAN" >>"$LOG"
[ "$STATUS" -eq 0 ] || fail "the plan (--dry-run) was refused."

# The owner's decision of 7 December 2026: the local models are brought up to date before each ask, so
# that a changed answer can come from a maker's new version. The names are the plan's own (its lines
# for local models). A model that could not be updated is noted, and the ask goes on with the file
# that is there: an update is never a reason to skip the month.
for model in $(sed -n 's/^  [^ ]* = [^: ]*:\([A-Za-z0-9._:\/-]*\), shown as .*, local (recorded as .*/\1/p' "$PLAN"); do
    if timeout 1800 ollama pull "$model" >"$STATE/last-update.txt" 2>&1; then
        echo "Model update: $model is at the maker's current version." >>"$LOG"
    else
        echo "Note: $model could not be updated; it is asked as it is on this PC. What the update said: $STATE/last-update.txt" >>"$LOG"
    fi
    ollama list 2>/dev/null | grep -F -- "$model" >>"$LOG"
done

# The command also ends without an error when a model was skipped or nothing was stored, so its own
# report is read as well (counts and reasons only: it never holds the words of a reply).
REPORT="$STATE/last-ask.txt"
LIVE_ALLOW_PAID_CALLS=YES "$PY" -m live_genesis.cli archive-chatbot-ask --max-usd "$MAX_USD" >"$REPORT" 2>&1
STATUS=$?
cat "$REPORT" >>"$LOG"
[ "$STATUS" -eq 0 ] || fail "the ask was refused or broke off (a setting, a model program that is not running, or a charge to reconcile)."
if grep -q -e "RUN INCOMPLETE" -e "RUN COMPLETE WITH GAPS" "$REPORT" || ! grep -q "^Stored as run " "$REPORT"; then
    fail "the ask ran but is not complete; some answers may be stored. Do not start it again: read the log and ask for help."
fi

date '+%Y-%m-%d %H:%M:%S %Z' >"$STAMP" || fail "the answers are stored, but the stamp file could not be written."
say "Done: the models were asked for $MONTH. The answers are stored on this PC and are NOT published."
say "Safety copy from before the ask: $COPY"
say "Next, by hand: scripts/publish-month.sh (you read every answer before anything goes public)."
say "Then make the locked copy for your cloud folder: docs/BACKUP.md, step 4."
