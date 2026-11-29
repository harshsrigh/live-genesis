---
name: karpathy-guidelines
description: Four working habits for writing or changing code, after Andrej Karpathy's notes on where coding models go wrong - think before coding, keep it simple, change only what was asked, and work toward a check you can run. Use whenever you write, edit, review or refactor code in this repository, together with live-genesis-dev (the map and the rules).
---

# Code-writing habits (after Karpathy)

Written in this project's own words, from Andrej Karpathy's public observations about coding models: they assume instead of asking, overbuild, touch code they were not asked to touch, and stop before proving the work. These habits lean toward care over speed; for a one-line fix, use judgement.

`CLAUDE.md` wins wherever it says something different. Read `live-genesis-dev` for where things live.

## 1. Think before coding

- Say what you take the request to mean before you start. If it can be read two ways, name both and ask the owner in plain words; do not pick silently.
- State the assumptions the change rests on. If one is shaky, check it in the code or ask.
- If a simpler way exists than the one asked for, say so first.
- If you are confused, stop and say what is unclear. Do not write code to hide it.

## 2. Simplicity first

- Write the least code that does what was asked. No feature, option, setting or abstraction that nobody requested.
- No handling for cases that cannot happen. No "flexibility" for a future nobody described.
- If the change came out at 200 lines and 50 would do, rewrite it.
- No new dependency (rule 14): the owner approves each one.
- Test: would a careful senior engineer call this overcomplicated? If yes, cut.

## 3. Surgical changes

- Touch only what the request needs. Every changed line should trace back to it.
- Do not tidy, rename, reformat or "improve" neighbouring code, comments or documents. Match the style already there, even where you would write it differently.
- Remove what your own change made unused (an import, a helper, a test). Leave older dead code alone; mention it instead.
- Never rewrite a recorded answer, a locked question or an approved file to make a change fit (rules 6 and 10).

## 4. Work toward a check you can run

- Turn the request into something that can pass or fail before writing code:
  - "fix the bug" becomes "a test that fails now and passes after";
  - "add a check" becomes "tests for the bad inputs, then make them pass";
  - "change a page" becomes "build it and look at it, and assert the words in a test".
- For more than one step, write the short plan with a check beside each step, then go step by step.
- Done means: an offline test covers the change, `python -m pytest -q` passes in full, and what could not be checked is said plainly.
- Report what happened, not what was hoped: a failing test with its output, a skipped step as skipped.

## How to tell it is working

Diffs hold only what was asked for. Questions come before the code, not after a mistake. Few rewrites for being too complicated. Every finished change names the check that proves it.
