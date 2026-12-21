# AGENTS.md: CleanDisk Repository Guide

This file guides AI coding agents working in `d:\CleanDisk` now and in future sessions.

## Project Summary

CleanDisk is a local Windows PowerShell 5.1 disk cleaner and auditor for Drive `C:` and Drive `D:`. It is triggered either by double-clicking `CleanDisk - VinTheGreat.bat` (auto-elevates to Administrator) or via CLI (`.\CleanDisk.ps1`).

## Source of Truth Documents

Read these before changing behavior or visual layout:
- `PRD.md`: Functional requirements, target lists, CLI flags, protected paths, and acceptance criteria.
- `DESIGN.md`: Terminal UI design direction (`Tactical Minimal`), palette, layout rules, and antislop dials.
- `CHECKPOINT.md`: Current project status, latest disk audit snapshot, completed work, and backlog.

## Repository Layout

```text
d:\CleanDisk\
├── CleanDisk.ps1                  # Main engine, target registry, scanner, and terminal UI
├── CleanDisk - VinTheGreat.bat    # Auto-elevating launcher for Windows
├── PRD.md                         # Product requirements (source of truth)
├── DESIGN.md                      # Terminal UI design specification
├── AGENTS.md                      # This file
├── CHECKPOINT.md                  # Session state and audit history
├── README.md                      # User-facing quick start and usage docs
├── archive\                       # Legacy one-off scripts from June 2026 (reference only)
├── docs\plans\                    # Historical v1.0 design/plan docs
└── logs\                          # Auto-generated cleanup run logs (gitignored or local)
```

## Non-Negotiable Engineering Rules

1. **PowerShell 5.1 Compatibility**: Do not use PowerShell 7+ syntax (`??`, `?:`, `&&`, `||`, `ForEach-Object -Parallel`, `$PSStyle`). Test with `powershell.exe` (Desktop 5.1).
2. **Single-File Core (YAGNI)**: Keep `CleanDisk.ps1` self-contained unless complexity genuinely demands splitting. Avoid introducing external modules or frameworks.
3. **Safety Guardrail First**: Every deletion must route through `Clear-FolderSafe` or `Remove-FileSafe`, which validate paths via `Test-SafeDeletePath`. Never delete without verifying the path is non-empty, resolved, below protected roots, and not an NTFS reparse point.
4. **Honest Accounting**: In live mode, report actual freed bytes (`Before - After`) and remaining locked bytes (`After`). Never report pre-delete size as freed when files fail to delete.
5. **Protected Data**: Never add auto-clean targets that remove `User/`, `WebStorage/`, `IndexedDB/`, IDE `extensions/`, browser profiles/cookies, MT5 `bases/` or `MQL5/`, FlowDesk trading data, Git `.git/`, databases, or app-bundled `node_modules` inside `D:\APPS\`.
6. **ASCII/UTF-8 Encoding**: Save `.ps1` files as UTF-8 with BOM (or ensure Unicode glyphs are constructed via `[char]0x....` codepoints) so Windows PowerShell 5.1 never mangles box-drawing characters.
7. **No ReparsePoint Traversal**: Always use the embedded `CleanDiskIO` C# helper when sizing or deleting folders so NTFS junctions are skipped.

## Adding or Updating a Cleanup Target

Targets live in the declarative `$TargetRegistry` array inside `CleanDisk.ps1`. Each entry defines:
- `Id`: Short unique slug (e.g. `ide-vscode-cache`)
- `Name`: Concise display label (<= 30 chars)
- `Category`: `System`, `Browsers`, `Dev`, `Apps`, `DriveD`, or `Deep`
- `Drive`: `C` or `D`
- `Tier`: `Safe` (runs by default) or `Deep` (runs only with `-Deep` or interactive confirmation)
- `Action`: Scriptblock returning `[PSCustomObject]@{ Before; After; Freed; Locked; Note }` (via standard helper `Invoke-PathsCleanup`)

When adding a target:
1. Update `PRD.md` first if it introduces a new category or risk profile.
2. Add the entry to `$TargetRegistry`.
3. Update `README.md` target table and `CHECKPOINT.md`.
4. Verify with syntax check and `-DryRun -Force`.

## Verification Commands

Run these before finishing any code change:

```powershell
# 1. PowerShell 5.1 AST syntax check
powershell -NoProfile -Command "$err=$null; [void][System.Management.Automation.Language.Parser]::ParseFile('d:\CleanDisk\CleanDisk.ps1',[ref]$null,[ref]$err); if($err){$err; exit 1} else {'SYNTAX OK'}"

# 2. Safe dry-run verification (no deletions)
powershell -NoProfile -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -DryRun -Force

# 3. Read-only scan verification
powershell -NoProfile -ExecutionPolicy Bypass -File d:\CleanDisk\CleanDisk.ps1 -Scan
```

<!-- antislop:start -->
## antislop
For UI, copy, people, mobile layout, or code comments work, read `antislop.md` (core) and then the skill for the task:
- UI / visual: `skills/antislop-ui/SKILL.md`
- Copy & text: `skills/antislop-copywriting/SKILL.md`
- People: `skills/antislop-human/SKILL.md`
- Mobile / responsive: `skills/antislop-layoutmobile/SKILL.md`
- Code comments: `skills/antislop-code/SKILL.md`
Before starting, ask the user when antislop applies: during the work, or after it is done.
<!-- antislop:end -->
