# hapi Audit Trail — the P(-1) hardening arc

> This directory holds the **completed** security/hardening
> passes. The process that produces them is CLAUDE.md
> **Process P(-1)** — a standing checklist, not a one-time gate.
> This README is the convention + index + the scope of the *next*
> pending arc.

## What this dir holds

- `YYYY-MM-DD-audit.md` — one file per completed P(-1) pass.
  Dated when the pass runs. Findings carry stable IDs (`F-NNN`)
  so issues and ADRs can cross-reference them durably.

A pass is **not** a feature changelog. It is the record of
walking the code with the four threat classes as lenses, the
findings (fixed / deferred / accepted), and the sign-off.

## When the arc runs

Per CLAUDE.md Process P(-1), re-run the checklist:

- on **any change** that touches a path argument, a syscall, the
  capability surface, or the audit-trail format;
- **always before a major-version cut**; and
- as the **wrap of a minor / patch line** before it's declared
  final and feature work resumes on the next line.

## The checklist (P(-1), six steps)

1. **Cleanliness** — `cyrius build`, `cyrius lint`, all tests pass.
2. **Benchmark baseline** — re-run the `sync` harness from
   [`../benchmarks.md`](../benchmarks.md); append a row if numbers
   shift > 2× or warm audit growth becomes non-zero.
3. **Internal review** — every path argument's validation; every
   syscall's return handling.
4. **External research** — GNU stow corner cases; audit-trail
   design references.
5. **Security audit** — the four threat classes (path traversal,
   symlink loops, TOCTOU, capability scope). File findings here.
6. **Documentation audit** — ADRs for new design choices;
   per-command guide pages for new surface; doc-health refresh.

## Index of passes

| Pass | Version at scan | Outcome |
|------|-----------------|---------|
| [`2026-10-29-audit.md`](2026-10-29-audit.md) | 1.7.0 → repaired in 1.7.1 | ⚠ **The capability boundary, a third time.** The resolver dropped the first byte of every relative symlink text it followed (F-065), so a relative link out of `$HOME` read as inside it — open since 1.1.1, on every target, because every boundary test planted an absolute link. F-064 – F-075, nine HIGH: also an unprobeable component kept as a name (F-066), rows compared by spelling (F-067), `--force` deleting before linking (F-068), a source leading back to its target (F-069), another package's files (F-070), concurrent adopts destroying a file (F-071), a trail outside any absolute base (F-072), cut manifest reads (F-073). Run as 14 finder units with paired reproduce/refute verifiers; ~120 distinct issues. All three tiers repaired in 1.7.1, F-064 – F-116; seven items accepted (the roadmap tracks them). **1.7.2 addendum** — the agnos arms after agnos 1.57.17 / 1.57.18: F-059 closed, F-117 (adopt's move could replace a file there) and F-118 (a change made but reported as failed was undone, which could delete a file's last name) fixed, item 122 closed, each revert run on a QEMU-booted kernel. F-078 retires an already-absent link with an additive `"absent":"1"`, and F-079 records a link the trail had lost, closing F-006. F-064: the suites' own `/tmp` leak exhausted the tmpfs inodes mid-pass. |
| [`2026-10-28-audit.md`](2026-10-28-audit.md) | 1.1.0 → repaired in 1.1.1 | ⚠ **The capability boundary, again.** F-035 – F-059: four HIGH, all on the boundary — `link --force` deleting a row's own source through a symlinked parent (F-045), `--root` through a symlink (F-051, so F-002 was live for `--root`), `..` collapsed before its symlink (F-052), an out-of-scope adopt crashing (F-054). 22 fixed in 1.1.1, 2 retroactive (F-035, F-036), F-059 accepted (adopt on a real agnos kernel; closed in 1.7.2). First pass to run the agnos target for real: under mirshi in CI and on a QEMU-booted kernel. **1.2.0 addendum** — the argument surface under cmdit: F-013, F-019, F-033 and F-051 re-walked and holding against an 819-line golden of the 1.1.1 binary; F-060 (LOW, a stray NUL on an empty `--root`) fixed in 1.2.0. 1.2.1 adds a model-checked differential fuzz, 50,000 lines against 1.1.1: no mismatch, one precedence shift the 1.2.0 record had missed. **1.3.0 addendum** — `sync`'s package scan and `--prune`: F-061 (MEDIUM, a removal whose trail entry failed after the pre-flight stayed removed, in `unlink` and `rollback` since F-055) fixed in 1.3.0. **1.4.0 addendum** — `created_dir` and removing what `link` made: F-062 (MEDIUM, never shipped — the removal walk resolved through a made directory swapped for a symlink) caught and fixed before release. **1.5.0 addendum** — the script-facing flags (`rollback --steps` / `--to`, `checkpoint --label`, `status --quiet`): no defect; F-063 (LOW, a write concurrent with a rollback is sealed inside its range) accepted. A 50,000-line differential fuzz against 1.4.0: no mismatch. **1.6.0 addendum** — `--absolute` and a link of either shape counting as hapi's: no finding; one hardening (rollback refuses an absolute text built from a relative `abs_source`). Fuzz against 1.5.0: no mismatch. **1.7.0 addendum** — `hapi fmt`: no finding; a 20,000-manifest model-checked fuzz of what it refuses, and an `fmt`-vs-`adopt` race in the concurrency harness. |
| [`2026-05-23-audit.md`](2026-05-23-audit.md) | 0.8.0 → v1.0 hardening | F-001 (HIGH, `..` bypass) **fixed**; F-003 (LOW, backup-copy TOCTOU) **fixed**; F-002 (MEDIUM, symlink escape) **deferred** to kavach; F-004 / F-005 **accepted** boundaries. Closed P(-1) Step 5 for the v1.0 cut. |
| [`2026-08-25-audit.md`](2026-08-25-audit.md) | 1.0.5 | ⚠ **The pass that broke the streak.** Nine HIGH findings where the two prior passes found none — the earlier lens checked the validators, not the writers. Twenty findings total; **all twenty are now closed** across 1.0.5 – 1.0.10 (see the arc note below). F-002 re-scoped off its void kavach dep gate and fixed at 1.0.8. |
| [`2026-05-24-audit.md`](2026-05-24-audit.md) | 1.0.0 (1.0.x-final) | Re-walk over the unchanged v1.0 surface. F-001/F-003 still fixed (test-asserted), F-002 still deferred (no kavach yet), F-004/F-005 still accepted. New F-006 (LOW, audit trail lost on state-dir wipe) **accepted** boundary. Reviewed the syscall-naming cleanup (behavior-neutral). |

---

## The arc after the 2026-08-25 pass — ✅ CLOSED (1.0.6 – 1.0.10)

That sweep left twenty findings open. They were scheduled as the
**1.0.x hardening arc** in
[`../development/roadmap.md`](../development/roadmap.md) and closed
across 1.0.6 – 1.0.10:

- **Tier 1** — the trail reader's 256 KB head cap (F-007/F-016/F-017,
  1.0.6), the unlocked manifest read-modify-write (F-012, 1.0.6), and
  per-component symlink resolution (F-015/F-002, 1.0.8).
- **Tier 2 / Tier 3** — the remaining eleven, batched into 1.0.9.
- **Target-conditional** — F-027 and F-031 in 1.0.10. These were
  recorded here as *blocked on an agnos runner*; **that was wrong.**
  mirshi builds in the tree and runs an agnos ELF as a native Linux
  process. `scripts/agnos-smoke.sh` now exercises the agnos build under
  it and CI runs it, so the gap cannot reopen silently.

Two lessons this arc paid for, both about blockers recorded once and
never re-checked: F-002 sat three months behind a dependency that did
not exist (kavach is a sandbox-execution framework, not a capability
service), and F-027/F-031 sat behind a runner that did.

---

## 1.0.x-final P(-1) pass — completed 2026-05-24

Ran 2026-05-24; outcomes in
[`2026-05-24-audit.md`](2026-05-24-audit.md) and the index above.
The scope below is the plan it executed.

**Trigger.** Wrap of the 1.0.x patch line, before v1.x feature
work (no-arg sync, `status --quiet`, `sync --prune`, …) opens.
The same "audit close to the line" cadence that produced the
v1.0 pass.

**Scope at scan time.** The v1.0 contract is frozen (command
surface, ADR 0001 manifest schema, ADR 0002 audit-trail format).
This arc is a *re-walk*, not a re-design — confirm the v1.0
findings still hold and weigh what's accumulated since
2026-05-23.

**Accumulated since the v1.0 pass:**

- **F-002 still open** — `cap_check_root_r` is lexical-only;
  symlink-component escape from `--root` is unfixed pending the
  kavach capability service. Re-confirm kavach has not shipped a
  stable API yet; if it has, the fix moves from this arc's
  "still-deferred" column into actual repair.
  ([`../development/issues/2026-05-23-cap-check-symlink-escape.md`](../development/issues/archived/2026-05-23-cap-check-symlink-escape.md))
- **NEW — state-loss recovery boundary** — a 2026-05-24
  drive-move dogfood run surfaced that a wiped
  `$XDG_STATE_HOME/hapi/` leaves `hapi list` / `hapi rollback`
  undercounting reality (re-`sync` is idempotent and writes no
  trail entry, so it doesn't reconcile the trail). Decide in
  Step 5 whether this is an **accepted boundary** (document it,
  like F-004/F-005) or earns a **re-seed** affordance.
  ([`../development/issues/archived/2026-05-24-audit-trail-lost-on-state-dir-wipe.md`](../development/issues/archived/2026-05-24-audit-trail-lost-on-state-dir-wipe.md))
- **NEW — bootstrap ergonomics** — no-arg `hapi sync` is the
  turnkey recovery command hapi lacks; the same dogfood run shows
  trail-recovery is the wrong discovery mechanism (fails closed on
  an empty trail) and root-scan is right. Not a security finding —
  noted here so Step 3/6 weigh it alongside the recovery story.
  ([`../development/issues/2026-05-24-no-arg-sync-bootstrap-recovery.md`](../development/issues/archived/2026-05-24-no-arg-sync-bootstrap-recovery.md))

**Per-step focus for this arc:**

1. **Cleanliness** — green as of 2026-05-24 (`build` OK,
   `235/235` tests + 1 example check). Re-run at scan time; a
   patch-line wrap should not regress this.
2. **Benchmark baseline** — no `cmd_link` / `audit` / `fs_link` /
   parser changes have landed since v0.9.0's baseline, so no new
   row is expected unless a 1.0.x patch touches the hot path.
   Re-run the harness to confirm warm audit growth is still zero.
3. **Internal review** — re-walk every path argument's validator
   and every syscall return; no new verbs since v1.0, so this is a
   confirmation pass, not net-new surface.
4. **External research** — re-check stow's hidden-file / `.keep`
   conventions and any audit-trail-format references that have
   moved since 2026-05-23.
5. **Security audit** — re-walk the four threat classes against
   the (unchanged) v1.0 surface; resolve the **state-loss
   recovery boundary** above (accept vs. re-seed) and re-confirm
   **F-002**'s deferral is still correct (kavach status). File a
   dated `YYYY-MM-DD-audit.md` with the outcome and an updated
   findings table.
6. **Documentation audit** — fold the disposition of the two
   2026-05-24 issues back into their files (`— RESOLVED` / accepted
   / archived as appropriate); refresh
   [`../doc-health.md`](../doc-health.md) for the docs this arc
   touches; ADR amendment only if Step 5 lands a behavior change
   (none expected — format/contract stay frozen).

**Sign-off bar.** Same as v1.0: the four threat classes
re-walked, each open finding either repaired-with-tests, deferred
with a tracked issue, or accepted with a documented boundary; the
dated audit file written and linked from the index above.

---

## Next arc — none scheduled

The next P(-1) arc fires on the standing rule — before a v2.0 cut,
or on the next change to a path argument, syscall, capability
surface, or audit-trail format. None scheduled. F-006 (state-dir wipe)
closed in 1.7.1 and F-059 (adopt on agnos) in 1.7.2; what stays accepted
is in [`../development/roadmap.md`](../development/roadmap.md).

Carry forward from the 2026-10-28 pass: **mirshi is not the kernel.**
A pass that touches hapi's agnos arm should also run on a QEMU-booted
agnos kernel — two of that pass's findings were invisible under mirshi.
The 1.7.2 addendum did, and one of its reverts passes under mirshi. Nor
is a sound disk the only one: F-118 needs a damaged filesystem, which the
suite imitates and a prepared image reproduces.
