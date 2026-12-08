"""scripts/monthly-ask.sh (the owner's scheduled ask) and scripts/publish-month.sh (publishing, by hand).

Offline: each test runs the real script inside a throwaway git repository with a stand-in for Python
that only writes down how it was called. No model, no network, no real database."""
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest

pytestmark = pytest.mark.skipif(
    os.name != "posix" or not all(shutil.which(tool) for tool in ("bash", "git", "flock")),
    reason="needs bash, git and flock (Linux or WSL)")

SCRIPTS = Path(__file__).resolve().parent.parent / "scripts"
PHRASE = "I have read every answer"

# Stands in for Python: one line per call (the switch for model calls as this call saw it, then the
# arguments), the file a backup or an export would write, and a failure when STUB_FAIL is among the arguments.
STUB = r"""#!/usr/bin/env bash
if [ "$1" = "-" ]; then exec python3 "$@"; fi
echo "${LIVE_ALLOW_PAID_CALLS-unset} $*" >>"$STUB_RECORD"
case " $* " in *" ${STUB_FAIL:-no such argument} "*) echo "stub: refused"; exit 3 ;; esac
case "$*" in
  *" backup "*) : >"${@: -1}" ;;
  *"--dry-run"*) printf '%s\n' "${STUB_PLAN_SAYS:-}" ;;
  *"--max-usd"*) echo "${STUB_ASK_SAYS:-Stored as run 4, collected 2026-12-05. Recorded in the operator audit log.}" ;;
  *"--export"*) mkdir -p published
    cat >published/archive.json <<'JSON'
{"schema": "x", "chatbots": {"apps": [{"label": "m1", "name": "Model One"}],
 "questions": [{"id": "C001", "text": "Is a hot dog a sandwich?"}],
 "runs": [{"number": 1, "collected_on": "2026-12-05"}],
 "answers": [{"id": 1, "run": 1, "question": "C001", "chatbot": "m1", "state": "answered", "reason": "", "text": "Old news."},
             {"id": 2, "run": 1, "question": "C001", "chatbot": "m1", "state": "answered", "reason": "", "text": "Nope\u001b[31m, a taco."}],
 "human_answers": []}}
JSON
    ;;
esac
"""


def git(cwd, *args, env=None):
    return subprocess.run(["git", *args], cwd=cwd, env=env, check=True, capture_output=True, text=True).stdout


@pytest.fixture
def box(tmp_path):
    """A clone on `main` with an origin to pull from and push to, the two scripts in it, and a clean environment."""
    env = {"PATH": os.environ["PATH"], "HOME": str(tmp_path / "home"), "XDG_STATE_HOME": str(tmp_path / "state"),
           "AOT_BACKUP_DIR": str(tmp_path / "backups"), "AOT_PYTHON": str(tmp_path / "stub-python"),
           "STUB_RECORD": str(tmp_path / "calls.txt"), "GIT_CONFIG_NOSYSTEM": "1",
           "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
           "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid"}
    (tmp_path / "home").mkdir()
    stub = tmp_path / "stub-python"
    stub.write_text(STUB, encoding="utf-8")
    stub.chmod(0o755)
    repo = tmp_path / "repo"
    git(tmp_path, "init", "-q", "--bare", "-b", "main", "origin.git", env=env)
    git(tmp_path, "init", "-q", "-b", "main", "repo", env=env)
    shutil.copytree(SCRIPTS, repo / "scripts")
    (repo / "published").mkdir()
    (repo / "published" / "archive.json").write_text(json.dumps({"chatbots": {
        "runs": [{"number": 1, "collected_on": "2026-12-05"}], "human_answers": [],
        "answers": [{"id": 1, "run": 1, "question": "C001", "chatbot": "m1", "state": "answered", "text": "Old news."},
                    {"id": 2, "run": 1, "question": "C001", "chatbot": "m1", "state": "answered", "text": "Same number, other words."}]}}), encoding="utf-8")
    git(repo, "add", ".", env=env)
    git(repo, "commit", "-q", "-m", "start", env=env)
    git(repo, "remote", "add", "origin", str(tmp_path / "origin.git"), env=env)
    git(repo, "push", "-q", "-u", "origin", "main", env=env)
    return {"tmp": tmp_path, "repo": repo, "env": env, "state": tmp_path / "state" / "answers-over-time"}


def ask(box, **extra):
    return subprocess.run(["bash", str(box["repo"] / "scripts" / "monthly-ask.sh")], env={**box["env"], **extra},
                          stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)


def calls(box):
    record = box["tmp"] / "calls.txt"
    return record.read_text(encoding="utf-8").splitlines() if record.exists() else []


def stamps(box):
    return sorted(p.name for p in box["state"].glob("asked-*")) if box["state"].exists() else []


def test_backup_then_plan_then_ask_and_the_switch_is_on_for_the_ask_alone(box):
    done = ask(box, LIVE_ALLOW_PAID_CALLS="YES")   # even when the caller's own environment carries the switch
    assert done.returncode == 0, done.stdout + done.stderr
    backup, plan, real = calls(box)
    assert re.fullmatch(r"unset -m live_genesis\.cli backup .*/backups/before-ask-\d{4}-\d\d-\d\d\.db", backup)
    assert plan == "unset -m live_genesis.cli archive-chatbot-ask --dry-run"
    assert real == "YES -m live_genesis.cli archive-chatbot-ask --max-usd 0.01"
    assert len(stamps(box)) == 1 and re.fullmatch(r"asked-\d{4}-\d\d", stamps(box)[0])
    assert "NOT published" in done.stdout and "scripts/publish-month.sh" in done.stdout and "docs/BACKUP.md" in done.stdout
    log = (box["state"] / "monthly-ask.log").read_text(encoding="utf-8")
    assert log.startswith("=== ") and "NOT published" in log
    assert git(box["repo"], "status", "--porcelain", env=box["env"]) == ""   # no state, log or copy inside the project


def test_the_ceiling_can_be_changed(box):
    assert ask(box, AOT_MAX_USD="0.05").returncode == 0
    assert calls(box)[-1] == "YES -m live_genesis.cli archive-chatbot-ask --max-usd 0.05"


def test_a_second_run_in_the_same_month_does_nothing(box):
    assert ask(box).returncode == 0
    again = ask(box)
    assert again.returncode == 0 and "Nothing to do" in again.stdout and "already asked" in again.stdout
    assert len(calls(box)) == 3


def test_a_failed_ask_leaves_no_stamp_and_is_not_tried_again(box):
    failed = ask(box, STUB_FAIL="--max-usd")
    assert failed.returncode != 0 and failed.stdout.startswith("Stopped: the ask was refused or broke off")
    assert stamps(box) == [] and len(calls(box)) == 3 and failed.stdout.count("\n") == 1   # one plain sentence
    assert "stub: refused" in (box["state"] / "monthly-ask.log").read_text(encoding="utf-8")
    assert ask(box).returncode == 0   # the same day: a second safety copy under a new name, then the ask
    assert len(list((box["tmp"] / "backups").iterdir())) == 2


def test_an_ask_that_skipped_a_model_or_stored_nothing_is_a_failure_too(box):
    """The command ends without an error in these cases; the script reads its report. The report's words are
    the command's own: if they are ever reworded there, this fails first."""
    source = (SCRIPTS.parent / "live_genesis" / "archive_chatbots.py").read_text(encoding="utf-8")
    for words in ('"RUN COMPLETE WITH GAPS:"', '"RUN INCOMPLETE:"', '"No reply was stored."', 'f"Stored as run {'):
        assert words in source
    for report in ("RUN COMPLETE WITH GAPS: 1 model skipped\nStored as run 4, collected 2026-12-05.",
                   "RUN INCOMPLETE: stopped\nStored as run 4, collected 2026-12-05.", "No reply was stored."):
        gaps = ask(box, STUB_ASK_SAYS=report)
        assert gaps.returncode != 0 and "is not complete" in gaps.stdout and "Do not start it again" in gaps.stdout
    assert stamps(box) == []


def test_a_refused_plan_or_backup_stops_before_any_model_call(box):
    for step in ("--dry-run", "backup"):
        assert ask(box, STUB_FAIL=step).returncode != 0
    assert stamps(box) == [] and not any(line.startswith("YES") for line in calls(box))


# The plan's lines for two local models and one priced model, as `render_ask_plan` writes them.
PLAN = ('Model answerers (label = endpoint:model, shown as), in the order they are asked:\n'
        '  phi4-mini = local:phi4-mini, shown as "Phi-4 mini (local)", local (recorded as $0 estimated), output limit 120 tokens\n'
        '  gemma3-4b = local:gemma3:4b, shown as "Gemma 3 4B (local)", local (recorded as $0 estimated), output limit 120 tokens\n'
        '  hosted = cloud:big-model, shown as "Big", local (recorded as $0 estimated), output limit 9 tokens", priced at its rates, output limit 120 tokens\n'
        'Questions (1), each asked once of each model with its exact prompt:')


# What the stand-in model program lists: the plan's two local models and a look-alike of the first.
HELD = ('if [ "$1" = list ]; then echo "NAME ID SIZE"; echo "phi4-mini:latest abc 2.5 GB"; '
        'echo "phi4-mini-reasoning:latest zzz 3.2 GB"; echo "gemma3:4b def 3.4 GB"; fi\n')
ASK = "YES -m live_genesis.cli archive-chatbot-ask --max-usd 0.01"


def model_program(box, body, plan=PLAN):
    """A stand-in for the local model program, first on PATH: it writes down how it was called."""
    folder = box["tmp"] / "bin"
    folder.mkdir()
    program = folder / "ollama"
    program.write_text('#!/usr/bin/env bash\necho "ollama $*" >>"$STUB_RECORD"\n' + HELD + body + "\n", encoding="utf-8")
    program.chmod(0o755)
    return {"PATH": f"{folder}{os.pathsep}{box['env']['PATH']}", "STUB_PLAN_SAYS": plan}


def model_calls(box):
    return [line for line in calls(box) if line.startswith("ollama") and line != "ollama list"]


def log_of(box):
    return (box["state"] / "monthly-ask.log").read_text(encoding="utf-8")


def test_the_local_models_are_updated_after_the_plan_and_before_the_ask(box):
    """Owner's decision of 7 Dec 2026. Only the plan's local models, by the plan's own names; the version
    in use is kept under a second name first."""
    assert 'f"  {a[\'label\']} = {a[\'endpoint\']}:{a[\'model\']}, shown as' in (
        SCRIPTS.parent / "live_genesis" / "archive_chatbots.py").read_text(encoding="utf-8")   # the line the script reads
    done = ask(box, **model_program(box, ""))
    assert done.returncode == 0, done.stdout + done.stderr
    order = [line for line in calls(box) if line != "ollama list"]
    assert order[1:] == ["unset -m live_genesis.cli archive-chatbot-ask --dry-run",
                         "ollama cp -- phi4-mini phi4-mini:previous", "ollama pull -- phi4-mini", "ollama show -- phi4-mini",
                         "ollama cp -- gemma3:4b gemma3:4b-previous", "ollama pull -- gemma3:4b", "ollama show -- gemma3:4b", ASK]
    log = log_of(box)
    assert ("Model update: gemma3:4b is at the maker's current version. The version from before is kept as "
            "gemma3:4b-previous.") in log and "gemma3:4b def 3.4 GB" in log
    assert "phi4-mini:latest abc" in log and "phi4-mini-reasoning" not in log   # the model's own line, no look-alike
    assert "big-model" not in "".join(model_calls(box)) and "Note:" not in log   # a shown name cannot make a priced line local
    assert len(stamps(box)) == 1


def test_a_model_that_cannot_be_updated_is_noted_and_the_month_is_still_asked(box):
    """One model fails, the next succeeds: the file the note names still holds what the failed update said."""
    done = ask(box, **model_program(box, 'if [ "$1 $3" = "pull phi4-mini" ]; then echo "no network"; exit 1; fi\n'
                                         'if [ "$1" = pull ]; then echo "fetched $3"; fi'))
    assert done.returncode == 0, done.stdout + done.stderr
    assert calls(box)[-1] == ASK and len(stamps(box)) == 1
    log = log_of(box)
    assert "Note: phi4-mini could not be updated; it is asked as it is on this PC." in log and "no network" not in log
    assert "Model update: gemma3:4b" in log
    said = (box["state"] / "last-update.txt").read_text(encoding="utf-8")
    assert said.index("== phi4-mini ==") < said.index("no network") < said.index("== gemma3:4b ==") < said.index("fetched gemma3:4b")


def test_nothing_is_downloaded_for_a_model_the_program_does_not_hold_or_a_name_that_cannot_be_read(box):
    """"local" in the plan means "on this PC", not "served by this program"."""
    plan = PLAN.replace("local:gemma3:4b,", "local:mistral,").replace("local:phi4-mini,", "local:phi4-mini@sha256-abc,")
    done = ask(box, **model_program(box, "", plan))
    assert done.returncode == 0, done.stdout + done.stderr
    assert model_calls(box) == [] and calls(box)[-1] == ASK
    log = log_of(box)
    assert "Note: mistral is not in this PC's model program; nothing is downloaded for it" in log
    assert "a local model whose name this job cannot read; it is not updated" in log


def test_a_new_version_that_cannot_be_read_is_replaced_by_the_one_from_before(box):
    done = ask(box, **model_program(box, 'if [ "$1 $3" = "show gemma3:4b" ]; then echo "unsupported" >&2; exit 1; fi'))
    assert done.returncode == 0, done.stdout + done.stderr
    assert model_calls(box)[-4:] == ["ollama cp -- gemma3:4b gemma3:4b-previous", "ollama pull -- gemma3:4b",
                                     "ollama show -- gemma3:4b", "ollama cp -- gemma3:4b-previous gemma3:4b"]
    assert "the new version of gemma3:4b could not be read; the version from before was put back" in log_of(box)
    assert "unsupported" in (box["state"] / "last-update.txt").read_text(encoding="utf-8")
    assert calls(box)[-1] == ASK and len(stamps(box)) == 1


def test_a_month_that_changes_during_the_updates_is_not_asked(box):
    """The stamp names the month the run began in; the ask dates its run itself."""
    env = model_program(box, 'if [ "$1" = pull ]; then : >"$STUB_RECORD.slow"; fi')
    clock = box["tmp"] / "bin" / "date"
    clock.write_text('#!/usr/bin/env bash\nif [ "$*" = "+%Y-%m" ] && [ -e "$STUB_RECORD.slow" ]; then echo 2999-01; exit; fi\n'
                     f'exec {shutil.which("date")} "$@"\n', encoding="utf-8")
    clock.chmod(0o755)
    late = ask(box, **env)
    assert late.returncode != 0 and late.stdout.startswith("Stopped: the month changed while the models were being updated.")
    assert stamps(box) == [] and not any(line.startswith("YES") for line in calls(box))


def test_a_backup_folder_inside_the_project_is_refused(box):
    refused = ask(box, AOT_BACKUP_DIR=str(box["repo"] / "data" / "copies"))
    assert refused.returncode != 0 and "inside the project" in refused.stdout
    assert calls(box) == [] and stamps(box) == []


def test_a_changed_file_or_another_branch_is_refused(box):
    script = box["repo"] / "scripts" / "monthly-ask.sh"
    script.write_text(script.read_text(encoding="utf-8") + "\n# edited\n", encoding="utf-8")
    dirty = ask(box)
    assert dirty.returncode != 0 and "changed files" in dirty.stdout
    git(box["repo"], "checkout", "-q", "--", "scripts", env=box["env"])
    (box["repo"] / "sheet.json").write_text("{}", encoding="utf-8")   # an untracked file is fine
    git(box["repo"], "checkout", "-q", "-b", "side", env=box["env"])
    branch = ask(box)
    assert branch.returncode != 0 and "'main'" in branch.stdout
    assert calls(box) == [] and stamps(box) == []


def test_a_failed_pull_stops_it(box):
    git(box["repo"], "remote", "set-url", "origin", str(box["tmp"] / "gone.git"), env=box["env"])
    failed = ask(box)
    assert failed.returncode != 0 and "git pull --ff-only" in failed.stdout and calls(box) == []


def test_only_one_run_at_a_time(box):
    import fcntl
    box["state"].mkdir(parents=True)
    with open(box["state"] / "monthly-ask.lock", "w") as held:
        fcntl.flock(held, fcntl.LOCK_EX)
        busy = ask(box)
    assert busy.returncode != 0 and "another monthly ask is running" in busy.stdout and calls(box) == []


def code_lines(name):
    return [line for line in (SCRIPTS / name).read_text(encoding="utf-8").splitlines() if not line.lstrip().startswith("#")]


def test_the_scheduled_script_cannot_publish_and_shows_no_settings():
    code = "\n".join(code_lines("monthly-ask.sh"))
    for word in ("export", "approve", "push", "git add", "git commit", "snapshot", "backup-encrypted", "gpg",
                 "--force", "set -x", "printenv", ".env"):
        assert word not in code, word
    assert code.count("LIVE_ALLOW_PAID_CALLS=YES") == 1
    assert "LIVE_ALLOW_PAID_CALLS=YES \"$PY\" -m live_genesis.cli archive-chatbot-ask --max-usd" in code


def test_the_publishing_script_adds_one_folder_and_asks_nothing_of_a_model():
    code = "\n".join(code_lines("publish-month.sh"))
    assert re.findall(r"git add[^\n|]*", code) == ["git add published "]
    for word in ("git add .", "git add -A", "git add --all", "commit -a", "archive-chatbot-ask", "archive-run",
                 "LIVE_ALLOW_PAID_CALLS", "set -x", "eval", "source ", "--force"):
        assert word not in code, word
    for script in ("monthly-ask.sh", "publish-month.sh"):
        assert os.access(SCRIPTS / script, os.X_OK)


def publish(box, typed=None):
    """Run publish-month.sh; with `typed`, in a terminal of its own in which that line is typed."""
    command = ["bash", str(box["repo"] / "scripts" / "publish-month.sh")]
    if typed is None:
        return subprocess.run(command, env=box["env"], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
    import pty
    master, slave = pty.openpty()
    try:
        os.write(master, (typed + "\n").encode())
        return subprocess.run(command, env=box["env"], stdin=slave, capture_output=True, text=True, timeout=60)
    finally:
        os.close(master)
        os.close(slave)


def test_publishing_refuses_without_a_terminal(box):
    refused = publish(box)
    assert refused.returncode != 0 and "cannot be scheduled" in refused.stdout
    assert calls(box) == [] and git(box["repo"], "status", "--porcelain", env=box["env"]) == ""


def test_publishing_stops_unless_the_sentence_is_typed_exactly(box):
    stopped = publish(box, PHRASE.lower())
    assert stopped.returncode != 0 and "nothing was approved" in stopped.stdout and "git checkout -- published" in stopped.stdout
    assert calls(box) == ["unset -m live_genesis.snapshot --export published --replace"]
    assert git(box["repo"], "log", "--oneline", "origin/main", env=box["env"]).count("\n") == 1


def test_publishing_shows_the_new_answers_then_approves_checks_and_pushes_one_folder(box):
    (box["repo"] / "sheet.json").write_text("{}", encoding="utf-8")   # the owner's own file: must stay at home
    done = publish(box, PHRASE)
    assert done.returncode == 0, done.stdout + done.stderr
    assert calls(box) == ["unset -m live_genesis.snapshot --export published --replace",
                          "unset -m live_genesis.snapshot --approve published --i-have-read-it",
                          "unset -m live_genesis.snapshot --check published"]
    assert "Model One, 2026-12-05" in done.stdout and "Is a hot dog a sandwich?" in done.stdout
    assert "Nope\\x1b[31m, a taco." in done.stdout and "\x1b" not in done.stdout   # a control character is shown, not sent
    assert "Old news." not in done.stdout and "1 new answer(s)" in done.stdout   # only an unchanged answer counts as read
    assert "https://harshsrigh.github.io/live-genesis/" in done.stdout
    pushed = git(box["tmp"] / "origin.git", "show", "--name-only", "--format=%s", "main", env=box["env"]).split()
    assert pushed[:2] == ["Published", "answers,"] and pushed[-1] == "published/archive.json" and "sheet.json" not in pushed
