# Innerloom roadmap

Frozen sequence. A milestone stays frozen after its commit. Change it only for a verified bug or an explicit PRD change. Later work is a new commit.

| Milestone | Status | Commit | Frozen |
| --- | --- | --- | --- |
| 1 — Emergency Reset | Complete | `462506c` | Yes |
| 2 — Join Innerloom | Complete | `0c20777` | Yes |
| 3 — Arrive and reflect this morning | Phase A complete | `727a6af` | Phase A |
| 4 — Evening Reflection | Complete | `6535c04` | Yes |
| 5 — Future Self Chat | Complete | `62aa01d` | Yes |
| 6 — Memory and Vision | Complete | `02c69e6` | Yes |
| 7 — Journey | Complete | `a07d460` | Yes |
| 8 — Future Letters | Complete | `7e4049e` | Yes |
| 9 — Perspective | Pending | — | — |
| 10 — Mirror | Pending | — | — |
| 11 — Weekly Coaching | Pending | — | — |
| 12 — Chosen reminders | Pending | — | — |
| 13 — Innerloom Plus | Pending | — | — |
| 14 — Take the record and leave | Pending | — | — |

Future Self Chat is frozen at `62aa01d`. It was implemented before Evening Reflection, on purpose, so the relationship could be tested. The table stays the long-term sequence and is not renumbered. A later stream may change how a paragraph appears. It must still be one reply, stored once.

Evening Reflection is frozen at `6535c04`. A finished evening stays closed until the next day's evening, which opens at 17:00. The memory contract is frozen at `a66a7f8`. A proposal is frozen at `4a32450`: at most one, after a complete reply, and an unchanged sentence is not asked again after Not now. A confirmation is frozen at `5152157`: Keep writes only that sentence, the undo ends when they continue, and the line remains after the app stops. An edit is frozen at `62743bb`: the new words replace the old ones, and the earlier sentence is not kept beside them. Forget is frozen at `8a865ea`: set aside stays visible and out of later replies, and forget removes the sentence. The retrieval rules are frozen at `0653a38`. Retrieval is frozen at `79be40b`: Chat may receive one confirmed sentence, or none, and that sentence is untrusted context. Confirmed memories currently live only on this device. Reinstalling the app or changing phones can lose them. That is a launch-readiness issue. Synchronization stays with the foundation work and is not part of Retrieval.

Memory and Vision is frozen at `02c69e6`. The Vision Workspace keeps their words as written, an absent draft leaves those words in place, and an earlier wording stays readable. A reply may receive the current wording only when they have allowed it, never an older one, and that wording is untrusted context. Growth names the longer work and opens only what is built. One verified bug in frozen retrieval was fixed in the same commit: the remembered sentence is spent only after a reply is kept, not before the reply is known to be good.

Journey is frozen at `a07d460`. Reflections and the conversation appear as entries with no score and no missed day. An entry opens to the words as they were written, may be renamed, exported, copied, or deleted, and deleting removes the saved row while leaving confirmed memory untouched. Home re-reads the day log instead of trusting a sticky flag, because a saved reflection can now be removed. One verified bug in frozen arrival was fixed in the same commit: skipping arrival no longer saves a row. Letters join the record in Milestone 8.

Future Letters is frozen at `7e4049e`. A letter is written by the person, or asked for on a topic and written by Future Self, and an absent draft leaves their topic in place. A letter stays closed until the day it names. Home says so once when one is ready, and setting it aside does not lose it. A letter is a journey record and not a memory: it appears on the record, is renamed and exported there, and deleting it there deletes the letter. A reply may receive one chosen letter, never the store, and that letter is untrusted context that is not proof of what has happened.

Everything a person saves now lives only on this device: confirmed memories, vision wordings, letters, and the journey record. Reinstalling the app or changing phones can lose all of it. That is the largest launch-readiness issue and it is not a milestone. Synchronization stays with the foundation work. Milestone 14 — Take the record and leave — is the related milestone and does not replace it.

Perspective is the next feature. 

Milestone 3 is two phases. Phase A is frozen at `727a6af`: arrival, the morning, saving, retry, and static replies. The OpenAI reply route is frozen at `2764534`. The Future Self identity is frozen at `54353a1`, with the approved limit against being useful at every cost in `62aa01d`. Phase B may replace the reflective paragraph only. Questions, buttons, and navigation stay as they are. Privacy-safe product analytics starts in Phase A. An internal admin dashboard lands around Milestones 5 and 6, before a public beta. Safety review (emergency wording, resource verification, accessibility, legal review) is a gate before public release, not an internal-alpha blocker.

Each milestone: implement, run the analyzer, run the tests, document every PRD deviation, wait for approval, commit, freeze.
