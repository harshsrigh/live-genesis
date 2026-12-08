# The monthly ask of the models, started by your PC

This guide is for you, the owner. Setting it up takes about fifteen minutes, once. After that your PC asks the models by itself once a month, and you only do the part that needs your eyes: reading and publishing.

**Why.** Until now every monthly ask of the group "AI models" was started through a Claude session on your PC, on your word each time. On 5 December 2026 you decided to let the PC's own scheduler start it instead. It is your job on your PC: you install it, you switch it on, and you can switch it off at any time. No Claude or Codex session installs it, starts it or runs an ask of its own.

There are two small programs:

| Program | Who starts it | What it does |
|---|---|---|
| `scripts/monthly-ask.sh` | the scheduler, once a month | asks the models and stores their answers on this PC |
| `scripts/publish-month.sh` | you, by hand, in the WSL window | shows you the new answers, waits for your sentence, then publishes |

## What the scheduled job does

In this order, and it stops at the first thing that goes wrong:

1. Checks that it is not already running, and that the models have not already been asked this month.
2. Checks that the project folder is on `main` with no changed files, and fetches the latest code (`git pull --ff-only`).
3. Makes a plain safety copy of the database (the same command as step 1 of `docs/MONTHLY-ROUND.md`), into `~/answers-over-time-backups`, under the name `before-ask-` and the date.
4. Prints the plan into its log (`archive-chatbot-ask --dry-run`; free, calls nothing).
5. Brings the local models up to date (your decision of 7 December 2026; see "Why the models are updated" below): for each local model the plan names, it asks the model program for the maker's current version (`ollama pull`). This is the one step that downloads something: nothing when the model is already current, otherwise the new model file (2 to 3.5 GB each for the four models of today). A model that cannot be updated (no Internet, the maker's server is down) is noted in the log and asked as it is on the PC; an update never stops the month. Three safeguards, added 7 December 2026 after a code review: only a model the model program already holds is updated (nothing is downloaded under a name it does not list); the version in use is kept first under a second name, `<name>-previous` or `<name>:previous` (it costs disk space only once a new version really arrives), and is put back at once if the program cannot read the new one; and if the updates run so long that a new month has begun, the job stops without asking, and the next start asks the new month.
6. Asks: every question, once, to each model, with a ceiling of $0.01 (`--max-usd 0.01`; the ceiling is a local estimate from token counts, not a limit at any provider). The switch for model calls is given to this one command only. It is not written into `.env` or anywhere else.
7. Writes a small file that says "asked this month" and a few plain lines at the end of the log.

## What it does not do

- **It publishes nothing.** It never exports, approves, commits or pushes. The answers sit in your database until you run `scripts/publish-month.sh` and type your sentence.
- **It makes no locked (encrypted) backup.** That needs your passphrase, and a passphrase is never stored anywhere. You make that copy by hand afterwards (`docs/BACKUP.md`, step 4).
- **It does not ask the chat apps.** ChatGPT, Gemini and Grok are still asked by you, by hand (`docs/MONTHLY-ROUND.md`).
- It does not try again by itself after a failure, and it never runs twice in one month.
- It does not start the model program, wake the PC, or send you a message. You look at the log.

## Why the models are updated

The first two months showed it: in December, 77 of the 84 answers were word for word the answers of November. The four models are files on your PC. Until 7 December 2026 they were kept exactly as first downloaded, and every ask is sent with the randomness switched off, so the same file gave the same words. A chat app changes because its maker changes the model; a file that never changes cannot.

So the job now fetches the maker's current version of each local model before it asks. The randomness stays off: when an answer changes, it is because the model file changed (or, for a few answers, small run-to-run differences), not because of a dice roll. Every answer's row in the data file carries the first twelve characters of the model file's fingerprint (`model_digest`), so a change can be traced to a new version.

Expect long quiet stretches. Makers rarely re-release a small model under the same name; more often they publish a new name, which would be a new answerer and your decision to add. On 7 December 2026 all four models were already the makers' current versions.

---

## Once: set it up

Do this in the WSL window, in the project folder, as in `docs/MONTHLY-ROUND.md`.

### Step 1. Check that the program is there

```bash
cd ~/live-genesis
git pull --ff-only
ls -l scripts/monthly-ask.sh scripts/publish-month.sh
```

You should see both names, each line starting with `-rwx`.

### Step 2. Choose the day and the time

Pick a day of the month from 1 to 28 (every month has those) and a time when the PC is normally on and you are signed in. The examples below use day 3 at 09:00.

### Step 3. Tell the scheduler

There are two ways. **Way A is the recommended one**: on Windows, WSL only runs while something is using it, so a timer inside WSL (way B) sleeps whenever no WSL window is open.

#### Way A: Windows Task Scheduler (recommended)

First find the name of your WSL system. In **Windows PowerShell**:

```
wsl -l -v
```

You should see a short table. The name in the first column (for example `Ubuntu` or `Ubuntu-24.04`) is what goes in place of `DISTRONAME` below.

Then, still in Windows PowerShell, one line (put your own name, day and time in):

```
schtasks /Create /TN "Answers Over Time monthly ask" /SC MONTHLY /D 3 /ST 09:00 /TR "wsl.exe -d DISTRONAME -- bash -lc '~/live-genesis/scripts/monthly-ask.sh'"
```

You should see a line that starts with `SUCCESS`. `/D 3` is the day of the month, `/ST 09:00` the time on a 24-hour clock.

*Seen on the owner's PC on 7 December 2026:* this line, with `Ubuntu`, `/D 1` and `/ST 10:00`, printed `SUCCESS: The scheduled task "Answers Over Time monthly ask" has successfully been created.` To look at what Windows stored:

```
schtasks /Query /TN "Answers Over Time monthly ask" /V /FO LIST
```

- **The quotation marks.** Windows stores the command with double quotes where the line has single ones: `wsl.exe -d Ubuntu -- bash -lc "~/live-genesis/scripts/monthly-ask.sh"`. That works: the first run started the program.
- **Signed in only.** The task's logon mode is "Interactive only": it runs only while you are signed in to Windows.
- **No catching up, no waking.** A task made this way does not wake the PC and has "run as soon as possible after a missed start" switched off. If the PC is off or asleep at the set time, that month is skipped until you start it by hand (step 4, or "Running it once by hand"). Read from the task's settings; a missed start itself has not been seen yet.
- **Battery.** On a PC with a battery the task does not start on battery power and stops if the PC goes onto battery while it runs. Keep it plugged in on that day.

All three can be changed in the Task Scheduler window (the task's "Conditions" and "Settings" tabs); the line above does not set them. If your project folder is not `~/live-genesis`, change that part of the line.

#### Way B: cron inside WSL (the alternative)

```bash
crontab -e
```

Add this one line at the end, save and close:

```
0 9 3 * * $HOME/live-genesis/scripts/monthly-ask.sh
```

The five fields are minute, hour, day of the month, month, weekday: this says 09:00 on the 3rd of every month. **The caveat:** it only fires if WSL is running at that minute and its `cron` service is on. Whether that service is on in your WSL was not checked (*not tested; check on the PC* with `service cron status`). If the time passes while WSL is closed, nothing happens until next month. Use only one of the two ways, not both.

### Step 4. Try the scheduler once, before the first real month

A run started by hand is a real ask (it calls the models), so do this only in a month in which the models have not been asked yet, and when everything in the next section is true. With way A, in Windows PowerShell:

```
schtasks /Run /TN "Answers Over Time monthly ask"
```

Then look at the log (below). If the models were already asked this month by the job, the log's last line says `Nothing to do: the models were already asked in` and the month; that also proves the scheduler reaches the program, and nothing was called.

---

## What must be true when it fires

- **The PC is on**, not asleep, and (way A) you are signed in to Windows.
- **The local model program is running** and has the four models. On the owner's PC it is a service inside WSL that starts by itself whenever WSL starts, so nothing has to be started by hand (seen on 7 December 2026: WSL was stopped, the task started it, and all four models answered). If it is not, the ask stores nothing or only part, the job reports a failure, and you ask for help before starting it again.
- **Nothing else has the database open for writing**: no import, no other ask, no Claude session working on it at that moment.
- **The project folder is on `main` with no changed files.** A sheet or a reply text file you have not added to git does not count; an edited project file does. An export that was started and not approved counts too, so finish or undo last month's publishing first.
- **Your settings are as they were for the last ask** (the `.env` file in the project folder: the database, the models). The job does not read, print or change that file itself; the commands it starts read it as always.
- **Nothing is waiting to be reconciled.** An unconfirmed charge blocks every ask until you reconcile it; the job then stops and says so in the log.

## Seeing what happened

Everything the job did is added to one file:

```bash
tail -n 40 ~/.local/state/answers-over-time/monthly-ask.log
```

Each run starts with a line like `=== 2026-12-03 09:00:01 CET monthly ask ===`. A good run ends with:

```
Done: the models were asked for 2026-12. The answers are stored on this PC and are NOT published.
Safety copy from before the ask: /home/YOURNAME/answers-over-time-backups/before-ask-2026-12-03.db
Next, by hand: scripts/publish-month.sh (you read every answer before anything goes public).
Then make the locked copy for your cloud folder: docs/BACKUP.md, step 4.
```

A run that failed ends with one line that starts with `Stopped:` and says what stopped it; the lines above it are what the commands themselves printed. The log holds plans, counts and reasons. It does not hold your settings file, a key or an address, and the report of the ask does not hold the words of an answer.

Before the ask, the log has one line per local model: `Model update: gemma3:4b is at the maker's current version. The version from before is kept as gemma3:4b-previous.`, or a line starting with `Note:` (the model could not be updated; the model program does not hold it; its name could not be read; the new version could not be read and the one from before was put back). After it comes that model's own line from the model program's list, with the short fingerprint of the file. A fingerprint that differs from last month's means a new version was fetched.

In the same folder: `asked-2026-12` (one small file per month that was asked; this is how the job knows), `last-plan.txt` and `last-ask.txt` (the plan and the report of the latest ask), `last-update.txt` (what the model program said about each model in the latest run, under a heading per model) and `monthly-ask.lock`. None of them is in the project folder, so none can end up on GitHub.

## Running it once by hand

In the WSL window:

```bash
~/live-genesis/scripts/monthly-ask.sh
```

It prints the same last lines as the log. This is a real ask, with the same rules: once a month, never twice. There is no option to force a second ask in the same month, on purpose.

## After it ran

1. **Publish, by hand.** In the WSL window:
   ```bash
   cd ~/live-genesis
   scripts/publish-month.sh
   ```
   It follows Part 4 of `docs/MONTHLY-ROUND.md`: it fetches the latest code, exports, and prints every new answer as plain text. Read them all. To approve you type this sentence exactly and press Enter:
   ```
   I have read every answer
   ```
   Anything else (or just Enter) stops it with nothing approved, and it tells you how to put the `published` folder back (`git checkout -- published`). After your sentence it approves, checks, sends only the `published` folder to GitHub and prints the address of the live site. It refuses to run when nobody is at the keyboard, so it cannot be scheduled: approving stays yours, in person, every month.
2. **Look at the live pages** a few minutes later (step 17 of `docs/MONTHLY-ROUND.md`).
3. **Make the locked copy** for your cloud folder and prove that it opens (`docs/BACKUP.md`, steps 4 and 5):
   ```bash
   python -m live_genesis.cli backup-encrypted --to ~/cloud-backups
   ```

If you collected the chat apps by hand in the same month, import them first (`docs/MONTHLY-ROUND.md`, Part 3) and publish once, for everything.

## Changing it

- **The day or the time.** Way A: switch it off (below) and run the `schtasks /Create` line again with the new `/D` and `/ST`. Way B: `crontab -e` and change the line.
- **The ceiling.** The default is `0.01`. To change it, put `AOT_MAX_USD=` and the amount in front of the program, inside the quotes. Way A: `... bash -lc 'AOT_MAX_USD=0.02 ~/live-genesis/scripts/monthly-ask.sh'"`. Way B: `0 9 3 * * AOT_MAX_USD=0.02 $HOME/live-genesis/scripts/monthly-ask.sh`.
- **The folder for the safety copies.** The same way, with `AOT_BACKUP_DIR=` and a folder **outside the project** (the job refuses one inside it). The default is `~/answers-over-time-backups`. These copies are plain, not locked: keep that folder out of your cloud folder.
- **The folder for the log and the monthly files.** `XDG_STATE_HOME=` and a folder; the job makes `answers-over-time` inside it. The default is `~/.local/state`.
- **Which Python.** The job uses `.venv/bin/python` in the project folder when it is there, which is your normal setup. `AOT_PYTHON=` names another one.

## Switching it off

Way A, in Windows PowerShell:

```
schtasks /Delete /TN "Answers Over Time monthly ask"
```

It asks you to confirm; answer `Y`. Way B: `crontab -e`, delete the line, save. From then on nothing starts by itself, and you are back to asking by hand or on your word (`docs/MONTHLY-ROUND.md`, "The models").

## If something goes wrong

**The log says `Stopped:`.** Read that line; it names the step. Nothing was published, and the job will not try again by itself.

**"the project has changed files that git has not saved yet"** or **"not on the branch 'main'".** Run `git status` in the project folder and send what it prints to whoever helps you with the code.

**"the latest code could not be fetched".** No Internet at that moment, or the project folder has commits of its own. Try `git pull --ff-only` by hand and read what it says.

**"the ask was refused or broke off".** The lines above it in the log give the reason in the command's own words: a setting, a charge to reconcile, a model that was already asked today.

**"the ask ran but is not complete; some answers may be stored".** A model was skipped or the run stopped part-way. **Do not start it again.** Send the last forty lines of the log to whoever helps you with the code. Your safety copy from before the ask is in `~/answers-over-time-backups`.

**The ask is not complete right after a model was updated.** If the log shows `Model update:` for a model and the ask then skipped that model, the new version may not work with the model program on this PC. The version from before is still there under its second name. Do not start the job again; ask whoever helps you with the code. Putting it back is one command per model, for example `ollama cp gemma3:4b-previous gemma3:4b` (*not tested on the owner's PC*).

**"the month changed while the models were being updated".** The downloads ran past midnight on the last day of a month. Nothing was asked. Start the job again; it asks for the new month.

**`scripts/publish-month.sh` stops at step 6 with "Author identity unknown" and "git commit failed. Nothing was published."** Git on this PC has not been told your name, so it cannot make the commit. This happened on the owner's PC on 7 December 2026. Your export is approved and waiting (git calls it "staged"); nothing is lost and nothing is public. Tell git who you are, once (the name and address appear publicly on GitHub with every publication; GitHub offers a "noreply" address for this in its email settings):

```bash
git config --global user.name "Your Name"
git config --global user.email "the address you chose"
```

Then take the waiting export back out of git's waiting list and run the program again; it exports again and you read and type your sentence again:

```bash
git restore --staged published
scripts/publish-month.sh
```

Or ask whoever helps you with the code to send the approved folder as it is.

**Nothing in the log for this month.** The scheduler did not start the job: the PC was off or asleep, you were signed out, or (way B) WSL was closed. Run it by hand when everything above is true.

**Anything else.** Stop, change nothing, and copy the message to whoever helps you with the code. Never paste your `.env` file or a passphrase with it.

---

*Checked on 5 December 2026 in a cloud session (Linux, bash 5, git 2.43), never on the owner's PC. `scripts/monthly-ask.sh` was run in a throwaway copy of the project with a stand-in for Python that only wrote down how it was called: the order (safety copy, plan, ask), the switch for model calls on for the ask alone, the ceiling, the second run in the same month ("Nothing to do"), and every refusal named above; the lines shown under "Seeing what happened" are the ones that run printed, with the folder and the day changed. `scripts/publish-month.sh` was run in the same throwaway copy, in a simulated terminal, against a scratch database with placeholder replies and a scratch folder standing in for GitHub: a wrong sentence (nothing approved), then the right one (the real export, approval and check, a commit of the two files in `published`, the push). The same checks run offline in `tests/test_scheduled_ask.py`.*

*Checked on the owner's PC on 7 December 2026 (Windows 11, WSL `Ubuntu`, the real database, the four local models), with the owner typing every command that installed or started something. Way A: the `schtasks /Create` line (day 1, 10:00) printed `SUCCESS`; `schtasks /Query ... /V /FO LIST` showed the stored command and the settings described under way A; `schtasks /Run` started the job while WSL was stopped. The log showed, in order: the code already up to date, the safety copy in `~/answers-over-time-backups`, the plan (21 questions, 84 calls, worst-case estimate $0.000000), the ask (run 5, every model complete with 21 recorded, none refused or skipped), the four closing lines beginning with `Done:`, and the stamp `asked-2026-12`. Windows reported the task's result as 0. The log held no address and no key. `scripts/publish-month.sh`, run by the owner in the WSL window: steps 1 to 5 worked (the pull, the export, the answers printed, the typed sentence, the approval, the check); step 6 stopped at `git commit` because git had no author name on the PC (see "If something goes wrong"). The approved folder was then committed and pushed for the owner by the session on the PC, after the full suite; the build passed and the live site showed the December answers.*

*Added on 7 December 2026, after that run: the update of the local models (step 5). Checked offline in `tests/test_scheduled_ask.py` with stand-ins for Python and for the model program: the order (plan, update of the plan's local models only, ask), and a failed update that is noted while the month is still asked. On the owner's PC, read-only: the names the job reads from the real plan are the four models, and the makers' registry served the versions already installed, so there was nothing to fetch. Not tested: the update step inside a real run of the job (the first is 1 January 2027), and a real download of a new version.*

*Changed later on 7 December 2026, after a code review of that step, and checked the same offline way: what the model program said is kept per model; a model it does not hold, or a name the job cannot read, gets a note and no download; the version in use is kept under a second name and put back when the new one cannot be read; the model's line in the log is its own, not a look-alike's; a month that changes during the updates is not asked. After a security review of the same step (no vulnerability found), two further safeguards: every name is passed to the model program after `--`, so it can never be read as an option, and a line of the plan counts as local only by the way it ends, so an answerer's shown name cannot make a priced line look local. Not tested against the real model program: the keeping and putting back (`ollama cp`, `ollama show`).*

*Still not tested: a start by the schedule itself on the set day (the first is 1 January 2027), a missed start, a start on battery, `schtasks /Delete`, cron inside the owner's WSL (way B; its service is running there, no line is installed), a commit and push to GitHub by `publish-month.sh` itself, and the merge it tries when a push is refused.*
