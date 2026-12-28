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
