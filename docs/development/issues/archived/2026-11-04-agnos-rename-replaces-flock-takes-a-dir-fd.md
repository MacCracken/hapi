# agnos 1.57.17: rename#31 replaces and flock#59 takes a directory fd — hapi's half of `adopt`, and `rename_noreplace`

> ## ✅ RESOLVED in 1.7.2 (2026-12-24)
>
> Both halves are fixed.
>
> - **Step 1, the lock's open.** `_hmw_lock` opens the package directory
>   through the new shim `hapi_open_dir`, `O_DIRECTORY` on every target, not
>   only agnos: the other kernels then refuse a path that is no directory.
>   On an agnos 1.58.2 kernel in QEMU the 1.7.1 sources gave the 93 / 100
>   measured below; 1.7.2 gives 184 / 184 on a longer suite, and reverting
>   the open alone fails 23 of its checks there.
> - **`hapi_rename_noreplace`.** The agnos arm now does what the Linux arm
>   does: `link#32`, which refuses an existing name in the kernel, then
>   `unlink#30`. A filesystem without hard links still falls back to the
>   probe and a rename. The race was staged with a second process creating
>   the same 400 names: the old arm replaced 43 of the 130 that process won,
>   the new one 0 of 1,183 (F-117).
>
> The same kernel change let `link --force` replace a file in one step on
> agnos too (F-068); through 1.7.1 the agnos arm removed the file first.

**Status:** closed in 1.7.2 — see [`CHANGELOG.md`](../../../../CHANGELOG.md)
§ [1.7.2] *Fixed on agnos*, and the
[1.7.2 addendum](../../../audit/2026-10-29-audit.md#172-addendum--2026-12-24)
of the audit. What follows is the report as filed.

**Filed:** 2026-11-04, from agnos (the 1.57.17 repair of
`docs/development/issues/2026-10-28-ext2-rename-cannot-replace-an-existing-file.md` in the agnos repo).
**Relates to:** [`2026-10-28-adopt-on-agnos-kernel.md`](2026-10-28-adopt-on-agnos-kernel.md) (F-059).
**Severity:** medium — `adopt` / `fmt` still fail closed on agnos until step 1 below lands; the `rename_noreplace` note
is a race that opened on agnos with the kernel change.

## What changed in agnos 1.57.17

- **ext2 `rename#31` replaces an existing destination** (POSIX), atomically with respect to a crash: the commit is one
  dirent rewritten in place, so after any cut and any `e2fsck` repair the name holds the old file or the new one.
  A directory replaces only an empty directory; directory-over-file / file-over-directory / over a non-empty directory
  are refused (-1). Two names of one inode: 0, nothing done. An fd open on the replaced file keeps reading it.
- **`flock#59` accepts an ext2 directory fd** (one opened `AO_DIRECTORY`), per inode, SH / EX / UN / NB as for files,
  released at close and exit.

Steps 2 and 3 of the 2026-10-28 issue are therefore fixed in the kernel. **Step 1 is still hapi's:** agnos `open#7`
refuses a directory without `AO_DIRECTORY`, so `_hmw_lock`'s `file_open(dir, O_RDONLY, 0)` is still -1 there.

## Measured (agnos 1.57.17 kernel, QEMU, hapi `tests/agnos.tcyr` built `--agnos`, booted as `/bin/agnsh`)

| build | result |
|---|---|
| hapi as of 2026-11-04, unmodified | **93 / 100** — `manifest_write` (append / remove / leftover: `-2`) and `fmt` (`could not lock the package directory`) fail at the lock |
| the same, with `_hmw_lock` opening the directory with `AO_DIRECTORY` under `CYRIUS_TARGET_AGNOS` (one line, in a scratch copy) | **100 / 100** |

The probe patch was:

```cyrius
    #ifdef CYRIUS_TARGET_AGNOS
    var fd = sys_open(dir, strlen(dir), AO_DIRECTORY);
    #else
    var fd = file_open(dir, O_RDONLY, 0);
    #endif
```

(`lib/fs.cyr`'s `dir_list` opens directories the same way on agnos.)

## `hapi_rename_noreplace` on agnos is now check-then-act

Its agnos arm (`src/agnos_compat.cyr`) pre-checks the new name with `readlink` + `stat` and then calls `hapi_rename`.
Until 1.57.17 the kernel refused an existing destination itself, so the window between the check and the rename could
not lose anything. Now `rename#31` REPLACES, so a name created in that window is replaced (F-071's property, on agnos
only). The Linux arm's shape works on agnos too and closes it: ext2 `link#32` refuses an existing name atomically
(the destination check and the dirent insert are one call under the kernel's filesystem lock), then `unlink#30` the old
name. agnos has no `renameat2(RENAME_NOREPLACE)`.
