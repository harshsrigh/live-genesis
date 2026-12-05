#!/usr/bin/env bash
# Publish the month's answers: run by the owner, by hand, in a terminal. Never by a scheduler, never by
# another program: it stops when nobody is at the keyboard.
#
# The steps are Part 4 of docs/MONTHLY-ROUND.md (steps 11 to 17): export, read every answer, approve,
# check, push. Approving is the owner's own act, each time: the script goes on only after the owner
# has typed the sentence below, letter for letter.
#
# Settings (optional): AOT_PYTHON. Nothing here prints the environment, .env, a key or an endpoint's
# address. Do not add `set -x`.
set -u

PHRASE="I have read every answer"
LIVE_URL="https://harshsrigh.github.io/live-genesis/"

if [ ! -t 0 ]; then
    echo "Stopped: this script must be run by you, in a terminal window. It cannot be scheduled. Nothing was done."
    exit 1
fi

stop() { echo; echo "Stopped: $*"; exit 1; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)" || exit 1
cd "$REPO" || stop "the project folder could not be opened."

if [ -n "${AOT_PYTHON:-}" ]; then PY="$AOT_PYTHON"
elif [ -x "$REPO/.venv/bin/python" ]; then PY="$REPO/.venv/bin/python"
else PY="python3"
fi

[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ] || stop "the project is not on the branch 'main'. Nothing was done."
git diff --cached --quiet || stop "something is already staged in git (git status shows it). Nothing was done."
[ -z "$(git status --porcelain --untracked-files=no -- . ':(exclude)published')" ] \
    || stop "the project has changed files outside 'published' (git status shows them). Nothing was done."

echo "1 of 6. Getting the latest code."
git pull --ff-only || stop "the latest code could not be fetched (git pull --ff-only). Nothing was exported."

# What is public today, to tell the new answers from the ones you read last time. Deleted at the end.
OLD="$(mktemp)" || stop "a temporary file could not be made. Nothing was exported."
trap 'rm -f "$OLD"' EXIT
git show HEAD:published/archive.json >"$OLD" 2>/dev/null || : >"$OLD"

echo
echo "2 of 6. Export (nothing is approved yet)."
if [ -n "$(ls -A published 2>/dev/null)" ]; then
    "$PY" -m live_genesis.snapshot --export published --replace || stop "the export was refused. Nothing was approved."
else
    "$PY" -m live_genesis.snapshot --export published || stop "the export was refused. Nothing was approved."
fi

echo
echo "3 of 6. Read every new answer. They are printed below as plain text, exactly as stored."
echo
# The answers are untrusted text: they are only printed, with every control character made visible.
"$PY" - "$OLD" published/archive.json <<'PY' || stop "the exported file could not be read. Nothing was approved."
import json, sys

def load(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return json.load(handle)["chatbots"]
    except (OSError, ValueError, KeyError, TypeError):
        return None

def plain(text):
    return "".join(c if c == "\n" or c.isprintable() else repr(c)[1:-1] for c in str(text))

old, new = load(sys.argv[1]), load(sys.argv[2])
if new is None:
    sys.exit(1)
questions = {q["id"]: q["text"] for q in new["questions"]}
names = {a["label"]: a["name"] for a in new["apps"]}
dates = {r["number"]: r["collected_on"] for r in new["runs"]}

def same(block, a):   # an answer is "read before" only when all of this is unchanged
    days = {r.get("number"): r.get("collected_on") for r in block.get("runs", [])}
    return (a.get("question"), a.get("chatbot"), days.get(a.get("run")), a.get("state"), a.get("text"))

shown = 0
for key, who in (("answers", None), ("human_answers", "Human")):
    seen = {same(old, a) for a in old.get(key, [])} if old else set()
    for a in new[key]:
        if same(new, a) in seen:
            continue
        shown += 1
        name = who or names.get(a["chatbot"], a["chatbot"])
        print(plain(f"--- {a['question']}  {questions.get(a['question'], '')}"))
        print(plain(f"    {name}, {dates.get(a['run'], '')}"))
        print(plain(a["text"]) if a.get("text") else f"(no words are published for this one: {plain(a.get('reason') or a.get('state'))})")
        print()
total = len(new["answers"]) + len(new["human_answers"])
print(f"{shown} new answer(s) are printed above. The file holds {total} in all; approving covers the whole file:")
print("  published/archive.json")
PY

cat <<EOF

You are looking for anything you would not want under a model's name, an app's name or yours:
something hateful, something about a real private person, something that reads as advice.
The automatic checks catch patterns (an email address, a link), not meaning.

Scroll up and read them all. If one of them should not be public, press Enter now and nothing is approved.

To approve, type this sentence exactly and press Enter:
  $PHRASE
EOF
read -r -p "> " reply || reply=""
if [ "$reply" != "$PHRASE" ]; then
    echo
    echo "Stopped: nothing was approved and nothing was published."
    echo "The export is still in the folder 'published', not approved. To put back what is public today:"
    echo "  git checkout -- published"
    echo "(If there was no 'published' folder before today, delete it instead.) Then ask for help:"
    echo "docs/MONTHLY-ROUND.md, 'You found a reply you do not want to publish'."
    exit 1
fi

echo
echo "4 of 6. Approve."
"$PY" -m live_genesis.snapshot --approve published --i-have-read-it || stop "the approval was refused. Nothing was published."

echo
echo "5 of 6. Check."
"$PY" -m live_genesis.snapshot --check published || stop "the check failed. Nothing was published."

echo
echo "6 of 6. Send the folder 'published', and nothing else, to GitHub."
git add published || stop "the folder could not be staged. Nothing was published."
git commit -m "Published answers, $(LC_ALL=C date '+%-d %B %Y')" || stop "git commit failed. Nothing was published."
if ! git push; then
    echo "The push was refused, most likely because someone pushed in the meantime. Merging and trying once more."
    git pull --no-rebase --no-edit || stop "the merge failed. Nothing was published; ask for help."
    "$PY" -m live_genesis.snapshot --check published || stop "the check failed after the merge. Nothing was published; ask for help."
    git push || stop "the second push was refused too. Nothing was published; ask for help."
fi

cat <<EOF

Done. Wait a few minutes, then look at the live pages (docs/MONTHLY-ROUND.md, step 17):
  $LIVE_URL
Then make the locked copy for your cloud folder, if you have not yet (docs/BACKUP.md, step 4).
EOF
