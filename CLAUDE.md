# Hunting Limited

**Read HANDOFF.md first, all of it, before doing anything else.** It says how the game is put together, how to build, test and post it, what Jeremy has decided, and what's next.

Jeremy isn't a programmer. Use plain words, and do the technical work yourself.

## Rules

- One main session is in charge. Use agents only for truly separate jobs, and never let two change the same files at once.
- The main session combines the work and makes sure it all runs together.
- Have a fresh agent that didn't build it test each version before Jeremy sees it.
- Ask Jeremy before posting anything publicly: a version, the source, an issue, a comment, a release. A yes covers only what he was shown.
- This project is public. Nothing personal goes in it: no saves, hunt logs, user folder names, email addresses, or things he sent for reference.
- Start a new session for each version or big feature. Before ending one, update HANDOFF.md and ask Jeremy to approve posting the source.
- Keep bugs and ideas in a list on GitHub (Issues on this project).
- Before the first commit, set the stand-in email address HANDOFF.md gives. Before changing anything big, read its list of things that must never change.
- Build, test and post only with `python tools/hl.py` (`py tools/hl.py` if Windows doesn't know `python`). It keeps Jeremy's real season out of it.
