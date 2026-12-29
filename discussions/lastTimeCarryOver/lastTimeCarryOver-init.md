# "Last time" carry-over — discussion opener

**Task:** #32 (explore only, nothing built) · **Opened:** 2026-12-29 · **Author:** claude (discussion
opener: framing, what the code does, my leans, open questions. Not a plan and not a decision. Reply
in-file; on your "execute" I'll transcribe a clean plan to
`.workbench/designer/current/task-plan-last-time-carry-over.md` and freeze this folder.)

---

## Why this discussion exists

You lean on **"Use last time's weights"** heavily and want **reps** carried forward too, not only
weights. We agreed on 2026-12-28 how to frame it:

- **Set-targets** = what you *plan* to do.
- **Last time** = what you *actually did*, carried forward. It is the link between sessions and sits
  on the **Compare** leg of the thesis ("am I ahead of last time?"), not Capture.

The confusing part today: the feature lives *inside* the set-targets screen as a switch, so it reads
as a planning option rather than as its own thing.

This is also the primary athlete's core job-to-be-done in the product requirements doc:
*"Know exactly what I lifted last time, see when I'm making progress…"*
(`discussions/proddevstudy/product-requirement-document.md`, line 23).

## What the code does today (verified 2026-12-28, spot-checked 2026-12-29)

- **Live prefill order** — `apps/frontend/src/lib/setPrefill.ts` `pickPrefillSet`: weight ramp →
  **last session's set at the same position** → your previous set in this session → nothing.
  Reps already travel this path.
- **Live inputs** — `apps/frontend/src/components/session/ExerciseBlock.tsx` `ActiveSetHero`:
  - weight = `targetWeight ?? lastSet.weight` (line 131)
  - resistance reps = `effectiveTargetReps ?? lastSet.reps` (line 135)
  - calisthenics reps = same shape (line 161)
  - **cardio reps = `effectiveTargetReps` only, with no fallback to last time** (line 157)
- **Planner switch** — `apps/frontend/src/components/session/AddExerciseSheet.tsx`
  `UseLastTimeToggle`. When it's on, no `targetWeight` is sent, so weight comes from history. **But
  the reps controls are still sent as `targetReps`, so planned reps always beat last time's reps.**
  Your reps are being overridden, not lost. That is the whole gap for the basic case.
- **Preview** — the switch previews weights only (`100 · 100 · 105`). The live "Last:" line already
  shows weight × reps × RPE.
- **Set count** comes from the plan, never from last session.
- **Which session is "last time"** — `GET /clients/:id/exercise-history/:exerciseId` returns every
  set of the last *completed* session, indexed by set position (CHANGELOG, exercise-UI task 6).

## My leans (yours to overrule)

1. **First move: a "Repeat last time" mode.** Carry weight × reps per set; the planner sends neither,
   so both fall through to history. Preview it as `100×8 · 100×8 · 105×6`. When there is no history,
   stay empty and invent nothing (the "derive, don't store" rule already settled for the weights switch).
2. **Keep weights-only as an option** for people who chase a rep target but reuse load. That makes it
   a three-way choice: Plan it / Last time's weights / Repeat last time. Or two, if weights-only turns
   out to be noise. Your call.
3. **Set count from last time comes second.** It changes how many rows the plan makes, so it touches
   more than the prefill.
4. **Progression step comes third, and only as an offer.** For example "+2.5 kg? You hit every rep last
   time." Never applied automatically. This matches "You're the coach" in the refusal positioning.

## Open questions

1. **Shape of the control.** Rename the switch to "Repeat last time" (weights + reps), keep
   weights-only as a narrower option, or replace it outright?
2. **Preview.** Show `weight×reps` per set? What should it show for a set position that last session
   didn't have (you did 3 sets then, the plan has 4)?
3. **Progression nudge.** Wanted at all? If yes: on what trigger (all reps hit? RPE under a
   threshold?), what step size, and where does it appear (planner, live set, or both)?
4. **Coverage beyond plain resistance:**
   - circuits: `CircuitBlock` is round-major, and per-member weight is already meant to come from live
     prefill (see related designs below)
   - L/R split sets: `repsLeft` / `repsRight` are already restored in `ExerciseBlock`
   - cardio: reps have no fallback today (line 157); time + intensity are "remembered"
   - calisthenics: reps already fall back
5. **What counts as "last time".** Only the last *completed* session (today's behaviour), or also
   partial or cancelled ones? Last session *of this exercise* regardless of template, or last time you
   ran *this template*?
6. **Naming.** "Last time" vs "Repeat last" vs something else. The label is also the concept's name in
   design report 5.

## Related discussions, designs and records

**Where this came from**
- `discussions/designReports/design-reports-final-pass-note.md`, section *"Last time" weights* — your
  framing, the verified gap, and why it gets its own report.
- Workbench task #32 notes — code map + the five original questions (this file supersedes them as the
  working copy).

**Where "Use last time" was designed (exercise-UI rework)**
- `discussions/exerciseUI/exerciseui-discuss.md` — locked: opt-in "Use last time", off by default,
  placed away from the numeric controls; ON = send no starting weight and let the history prefill
  take over.
- `discussions/exerciseUI/exerciseui-task-plan.md` — task 5 built it.
- `docs/design-reports/set-targets-input.md` — "Use last time — derive, don't store" (report section).
- `story/garden/set-targets/use-last-derive-dont-store.md` — the garden note behind it.

**Neighbouring decisions this has to respect**
- `.workbench/designer/current/task-plan-set-position-averages.md` (2026-08-26) — per-set-position
  prefill fix, and why averages must **never** feed the prefill ("a weight they lifted three weeks ago
  instead of the one they lifted last time"). Also: weight alone hides the set, so `118×6` ≠ `118×10`.
  That supports carrying reps.
- `docs/CHANGELOG.md` — weight ramp (`targetWeightStep`, "+ / set"): ramp beats history in the
  prefill, and is sent only when "Use last time" is off.
- `docs/design-reports/circuits.md` + `story/garden/circuits/per-member-targets-resolution.md` —
  weight is athlete-owned, so it comes from live prefill; vary reps via All-same / Per-exercise. Not
  built. A "Repeat last time" mode may be the natural way to get per-member reps too.

**Downstream**
- `story/backlog.md` item 5, *"Last time — the link between sessions"* — the fifth design report.
  It waits on this discussion and should carry the outcome as a beat.

---

_Your reply below._
