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
#
# Only a model this PC's model program already holds is updated ("local" in the plan means "on this
# PC", not "served by this program"): nothing is downloaded under a name it does not list. Before an
# update the version in use is kept under a second name (`<name>-previous` or `<name>:previous`; it
# shares its files, so it costs disk space only when a new version arrives). A new version the program
# cannot read is replaced by the kept one at once; one that reads but will not answer shows as gaps in
# the ask, and docs/SCHEDULED-ASK.md says how the owner puts the kept one back by hand.
# A plan line counts as local only when it ENDS the way a local line ends, so a shown name cannot make a
# priced line look local; every name is passed after `--`, so it can never be read as an option.
UPDATE="$STATE/last-update.txt"
: >"$UPDATE"
held() { ollama list 2>/dev/null | awk -v m="$1" '$1 == m || $1 == m ":latest"'; }   # that model's own line, no look-alike
while IFS= read -r line; do
    model="$(printf '%s\n' "$line" | sed -n 's/^  [^ ]* = [^: ]*:\([A-Za-z0-9._:\/-]*\), shown as ".*", local (recorded as \$0 estimated), output limit [0-9]* tokens$/\1/p')"
    if [ -z "$model" ]; then
        echo "Note: the plan has a local model whose name this job cannot read; it is not updated and is asked as it is." >>"$LOG"
        continue
    fi
    if [ -z "$(held "$model")" ]; then
        echo "Note: $model is not in this PC's model program; nothing is downloaded for it and it is asked as it is." >>"$LOG"
        continue
    fi
    case "${model##*/}" in *:*) keep="$model-previous" ;; *) keep="$model:previous" ;; esac
    echo "== $model ==" >>"$UPDATE"
    ollama cp -- "$model" "$keep" >>"$UPDATE" 2>&1 || keep=""
    if ! timeout 1800 ollama pull -- "$model" >>"$UPDATE" 2>&1; then
        echo "Note: $model could not be updated; it is asked as it is on this PC. What the update said: $UPDATE" >>"$LOG"
    elif ollama show -- "$model" >/dev/null 2>>"$UPDATE"; then
        echo "Model update: $model is at the maker's current version.${keep:+ The version from before is kept as $keep.}" >>"$LOG"
    elif [ -n "$keep" ] && ollama cp -- "$keep" "$model" >>"$UPDATE" 2>&1; then
        echo "Note: the new version of $model could not be read; the version from before was put back and is asked. What the update said: $UPDATE" >>"$LOG"
    else
        echo "Note: the new version of $model could not be read and the version from before could not be put back. What the update said: $UPDATE" >>"$LOG"
    fi
    held "$model" >>"$LOG"
done < <(grep ', local (recorded as \$0 estimated), output limit [0-9]* tokens$' "$PLAN")

# The updates can take long. The stamp is for the month this run began in, and the ask dates its run
# itself: if the month changed meanwhile, nothing is asked and the next start asks the new month.
[ "$(date +%Y-%m)" = "$MONTH" ] || fail "the month changed while the models were being updated. Nothing was asked; the next start asks the new month."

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
