# Design Reports — Final Pass: review & confirm

**To:** the writer · **From:** Claude (companion) · **Date:** 2026-11-19
**Re:** task #27 — final-draft pass across the four reports in `docs/design-reports/`
(`body-map` · `exercise-type-coding` · `circuits` · `set-targets-input`), committed `e9a14e8`.

> Posture: companion. **Nothing below is applied yet.** This note is for you to review and confirm;
> once you say yes (per item), I fold the edits into the staged files and you commit.

---

## 1. Factual pass — done, clean

I ran every load-bearing code claim against the source. All four reports tell the truth about the code:

- **Files/identifiers all exist:** `exerciseTypeTheme.ts` (+ `EXERCISE_TYPE_THEME` as the single
  source, consumed by `exerciseLabels.ts`), `ExerciseTypeBadge` (+ the `showIcon` prop), `BodyHeatMap`,
  `MuscleMap`, `lib/circuits.ts`, `CircuitBuilderSheet`, `CircuitBlock`, `NumberField`, `DragStepper`,
  `AddExerciseSheet`.
- **The "density-aware" claim checks out:** `ExerciseCard` really does render the badge with
  `showIcon={false}` (label-only on the card).
- **The heat buckets are exact:** `heatRamp.ts` is `1–2 · 3–4 · 5–6 · 7–9 · 10+` → five tiers, grey
  when untrained — matches the body-map report word for word. The red-means-soreness rationale is even
  written into the code comment.

No factual edits needed anywhere. The openers ("In one line"), the Act Zero sections, and the
"decision this report changed / records" beats are all strong and distinct — I wouldn't touch them.

---

## 2. Decision A — the through-line's stance (needs your call)

This is the only *structural* issue, and it only shows up when the four are read as a **set**. All four
close on the same idea — *honest representation · derive-don't-store · colour never lies about its
variable* — but they take **inconsistent stances on how settled it is:**

| Report | Framing today |
|---|---|
| `body-map` | "the app's **deepest visual principle**" — bedrock |
| `exercise-type-coding` | "a **thread** … *(offered as a thread, not a settled law)*" — hedged |
| `circuits` | "the same **thread** … *(offered as a thread, not a law)*" — hedged |
| `set-targets-input` | "the **design-values layer**" — neutral |

So the flagship idea of the collection is asserted as bedrock in the first report and walked back to
"not a law" in the next two. Read together it looks copy-pasted-then-second-guessed.

**My recommendation: settle it — drop the hedge.** You've *earned* "settled": four features arrived at
independently and all landing on derive-don't-store + colour-never-lies **is** the evidence. The
"not a law" parenthetical undersells the strongest thing the set has going for it. But it's your stance
to pick.

**If you confirm "settled":** I'd remove the two "(offered as a thread, not a law)" parentheticals
(type-coding, circuits), and make all four name the through-line the same way — and vary the *wording*
of the closers so they read as four facets of one principle rather than one paragraph pasted four times.

**If you'd rather keep it "offered":** then `body-map`'s "deepest visual principle" is the outlier and
softens to match — same alignment, opposite direction.

---

## 3. Decision B — Status-line format (cosmetic, quick yes/no)

The four `Status:` lines are each shaped differently (commit / feature# / scope / scope-phrase):

- body-map: `shipped (absolute 5-tier scale live, commit 1e2e0bf)`
- type-coding: `shipped (#25 — lib/exerciseTypeTheme.ts + ExerciseTypeBadge)`
- circuits: `shipped (v1, resistance-only)`
- set-targets: `shipped (resistance path reworked)`

**Proposed single shape:** `shipped — <scope phrase> (<commit or #ref, if one anchors it>)`. The
cited anchor can still differ per report (some have a commit, some a feature#) — it's the *shape* that
becomes consistent. No content lost. Confirm and I apply.

---

## 4. Consider: these as additions to the arisme product showcase

Worth doing — parking it as a cross-project idea, not starting it here.

**Why they fit.** The four reports are already standalone, lead felt-first, and run on a clean
three-lens spine (aesthetics · affordance · product-story). That's exactly the shape a *product-design*
showcase piece wants — they demonstrate product thinking, not just "here's a feature." Just Train is a
real shipped product with a thesis (Capture → Compare → Communicate), which gives the showcase a spine
to hang them on.

**What adaptation they'd need for a public showcase (they're internal docs today):**
- Soften or lift out the internal furniture — commit hashes, `task #NN`, raw file paths — or reframe
  them as "under the hood" rather than load-bearing citations. A reader of andrewritter.me doesn't need
  `1e2e0bf`; the *decision* it records is the interesting part.
- Decide the unit: four separate showcase entries, or one "Just Train — design" cluster with four
  pieces under it. (My lean: a cluster — they're stronger as a set, and the set-level through-line from
  Decision A becomes the cluster's framing.)

**Boundary.** This is **arisme-repo work** (andrewritter.me — Astro 7 + React islands; it already has a
"studies" section). It does **not** happen in the trainer repo, and I can't see the arisme structure
from this project — so the concrete port (entry format, routing, island vs static) gets decided when
you're in the arisme project. I've recorded it in the arisme memory pointer so it surfaces there too.

---

## Confirm checklist

- [ ] **A — stance:** settled (drop the hedge, my rec) · or · offered (soften body-map instead)
- [ ] **B — Status lines:** apply the single shape · or · leave as-is
- [ ] **Arisme showcase:** yes, port the set (decide format in the arisme repo) · or · not now

Once A and B are confirmed I make exactly those edits to the four files, nothing more, and stage them
for your commit (`docs(design-reports): final-pass — unify through-line + status lines`).

A and B confirmed as your suggestion
yes port the set.
one other feature ive been using alot is last set weights. I think we can improve this by including reps, but this is different from set-targets, right? Its a connection fiber between workouts and when we are developing later, we should explore how to improve this. can you make a note in the queue to explore those improvements to make that utility stronger for the athlete? also, consider adding it as a key feature in the reports

---
## Claude reply — 2026-12-28

**A and B are applied** to the four files in `docs/design-reports/`, exactly as proposed and nothing
else. They're staged for your commit.

**A — the through-line is now settled.** Both "(offered as a thread, not a law)" hedges are gone, and
all four closers now name the same principle, **honest representation**. Each one says it a
different way:
- `body-map` — unchanged. It already called it "the app's deepest visual principle."
- `exercise-type-coding` — "the app's design principle — **honest representation** — at the level of
  colour and mark." The supporting points are unchanged.
- `circuits` — "carry the app's design principle … into motion." I swapped the old last line ("The same
  instinct, in motion.") for one that contrasts it with the reading-side reports: "Where the body map
  and type coding hold still to be read, a circuit has to stay honest while it moves."
- `set-targets-input` — "the design-values layer" became "the principle underneath them — **honest
  representation** — expressed here as values:" and then the same three values as before.

**B — the status lines now share one shape:** `shipped — <scope> (<anchor>)`.
- body-map: `shipped — absolute 5-tier scale live (commit 1e2e0bf)`
- type-coding: `shipped — lib/exerciseTypeTheme.ts + ExerciseTypeBadge (#25)`
- circuits: `shipped — v1, resistance-only`
- set-targets: `shipped — resistance path reworked`

**Arisme port — noted as yes.** It still happens in the arisme repo. The plan stays a single
"Just Train — design" cluster, framed by the now-settled principle, with internal details (commit
hashes, task numbers, file paths) stripped out. It gets picked up next time you're in that project.

### "Last time" weights

**You're right that it's a different thing from set-targets.** Set-targets is what you *plan* to do.
Last time is what you *actually did*, carried forward. That makes it the link between sessions, and
in the thesis it sits on **Compare** ("am I ahead of last time?"), not on Capture. The confusing part
is that it currently lives *inside* the set-targets screen, as the "Use last time's weights" switch.

What the code does today, which makes the improvement smaller than it sounds:
- The live session already carries reps across. The input picks, in order: the ramp, then last
  session's set at the same position, then your previous set today (`lib/setPrefill.ts`). Reps travel
  that path too.
- **The gap is in the planner.** With the switch on, no weight is sent, so weight comes from history.
  But the reps controls are still sent as planned reps, and in the live input planned reps always
  beat last time's reps (`ExerciseBlock.tsx`). Your reps are being overridden, not lost.
- The switch's preview shows weights only (`100 · 100 · 105`), even though the live "Last:" line
  already shows weight × reps.

So the obvious first move is a "Repeat last time" mode that carries weight *and* reps per set,
previewed as `100×8 · 100×8 · 105×6`. Set count and an offered progression step (for example +2.5 kg
once every rep was hit) come after that. **It's in the queue as task #32** (explore only, nothing
built), with the code map and five open questions: the toggle's shape, the preview, the progression
nudge, coverage for circuits, split sets and cardio, and which session counts as "last time."

**As a key feature in the reports, I'd make it a fifth standalone report, not a section of
set-targets.**
- **Why separate:** its story is different (continuity, the Compare leg), and the report queue's rule
  is one report per feature. Folding it into set-targets would bury the part you actually use most
  under the planning screen.
- **Why not right now:** a report written today would describe the version where planned reps
  override last time. Better to render it after #32 settles the shape. Then the report can carry
  that decision as a beat, the way body-map carries the 5-tier change.
- **What I'd do now:** add it to the tail of `story/backlog.md` as item 5, "Last time — the link
  between sessions," marked *waits on #32*. I haven't added it yet, because the backlog is your
  queue.

Commit message for the staged report edits:
`docs(design-reports): final-pass — unify through-line + status lines`

Open for you:
- [ ] Add "Last time" to the report backlog as item 5, waiting on #32: yes · not yet
_— end Claude reply —_
---
