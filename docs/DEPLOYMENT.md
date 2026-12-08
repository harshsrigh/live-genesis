# Deployment tracker

Started 29 November 2026 on the owner's word. One line per task; change the Status here when something moves. The owner keeps a copy in OneNote; this file is the source.

Status words: Open, In progress, Waiting, Blocked, Routine, Running, Done.


## 1. Make the live site ready for visitors (free)

| ID | Task | Who | Status | Notes |
|---|---|---|---|---|
| D1 | Try "Save card" on a real phone and note what happens | Owner | Open | Oldest open item. Results go in docs/SHARE-CARD.md. |
| D2 | Decide: one small script for a phone share menu and a copy button, yes or no | Owner | Open | Decide after D1. A yes ends "no script on any page". |
| D3 | A "page not found" page | Cloud session | Done | Live since 29 Nov 2026. |
| D4 | A sitemap so search engines find every question page | Cloud session | Done | Live since 29 Nov 2026. |
| D5 | Independent review on Windows (collector, backup, workflow, pages) | Codex | Waiting | Instructions given 26 Nov. No report yet. |
| D6 | Make card pictures in a separate job that cannot publish | Cloud session | Waiting on D5 | Only if the review says it is worth it. |
| D7 | Decide: "How it works" still speaks of apps and a Human column while only models are shown | Owner | Open | Change the words now, or leave them until the first hand-collected month. |
| D8 | Repository description, link and topics on GitHub | Owner | Done | Seen set on 29 Nov. |

## 2. Keep the data safe

| ID | Task | Who | Status | Notes |
|---|---|---|---|---|
| D9 | First encrypted backup, checked and seen in the cloud folder | Owner + PC session | Done | 24 Nov 2026. |
| D10 | Try a full restore once, into a scratch folder | Owner + PC session | Open | Never run. docs/BACKUP.md, "Getting everything back". |
| D11 | A backup after every collection | Owner + PC session | Routine | In docs/MONTHLY-ROUND.md. Check the sync program is running. |

## 3. Tell people

| ID | Task | Who | Status | Notes |
|---|---|---|---|---|
| D12 | Decide the name and the handles | Owner | Open | "Answers Over Time" is generic; handles not checked. |
| D13 | Create the Instagram account by hand and publish post 1 | Owner | Open | Kit: social/instagram/. No software signs up or posts. |
| D14 | Publish post 2 ("asked again") before the December collection | Owner | Open | The picture says "Next month". |
| D15 | Decide: a web address of your own (optional) | Owner | Open | Costs money every year; the price depends on the name. Free address works fine. |

## 4. Run it every month

| ID | Task | Who | Status | Notes |
|---|---|---|---|---|
| D16 | December: ask all twenty-one questions, back up, export, approve | Owner + PC session | Open | Only on the owner's word, each time. |
| D17 | First month collected by hand from ChatGPT, Gemini and Grok | Owner | Open | The actual product. The ten main questions lock at the first import. |
| D18 | Weekly trend ideas, Mondays | Scheduled task | Running | Ideas only; the owner picks. |
| D22 | Switch on the monthly job on the PC so the models are asked without Claude | Owner + PC session | Done 7 Dec 2026 | Installed by the owner with Windows Task Scheduler: day 1 of every month at 10:00 (the PC's clock), defaults kept (safety copies in `~/answers-over-time-backups`, ceiling $0.01). First run started by the owner on 7 Dec 2026: run 5, 84 answers, published. Next start: 1 Jan 2027. Runs only while signed in, not on battery, no catch-up after a missed start. Publishing stays by hand: `scripts/publish-month.sh`; its last step needs a git author name on the PC, which is not set yet (`docs/SCHEDULED-ASK.md`). |

## 5. A cloud server (not started, on purpose)

| ID | Task | Who | Status | Notes |
|---|---|---|---|---|
| D19 | Decide whether a server is needed at all | Owner | Open | Needed only to collect without the PC switched on. The site itself is already hosted, free. |
| D20 | First real collection from free hosted models (OpenRouter) | Owner | Open | Before any server: no credits, auto top-up off, key limit 0. Never run for real yet. |
| D21 | Choose a small server and a continuous copy of the database; cost estimate | Cloud session, owner approves | Blocked by D19, D20 | Spending and any new software need the owner's yes. |

## What "deployed" means here

The site is already public on GitHub Pages and rebuilds on every push. This phase is about making it dependable and findable, proving the data can be recovered, and telling people. A server of our own (part 5) is a later choice, not a requirement.
