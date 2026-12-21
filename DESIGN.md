# DESIGN.md: CleanDisk v2.0 Terminal UI

## 1. Identity & Direction

- **Style Name:** Tactical Minimal
- **Personality:** Quiet, precise, instrument-like utility. Looks like a well-calibrated diagnostic console rather than a novelty script.
- **Target Surface:** Windows PowerShell 5.1 (`conhost.exe` and Windows Terminal), default dark console background, monospace grid, 92 columns wide (`mode con: cols=92 lines=44`), gracefully readable down to 80 columns.

## 2. Antislop Dials

| Dial | Value | Meaning in CleanDisk Terminal UI |
|---|---|---|
| **ENERGY** | `1` (Calm) | Restrained chrome, crisp thin borders, zero decorative banners or emoji noise. |
| **RHYTHM** | `2` (Balanced) | Distinct visual structure per phase: compact header card, disk meter bars, aligned step stream grouped by category, and a structured summary table at the end. |
| **MOTION** | `1` (Minimal) | No artificial `Start-Sleep` animation loops or background runspace flickering. Single-line in-place status update during active step execution, then clean final row. |

## 3. Color Palette (PowerShell ConsoleColor)

Active palette is capped at 3 semantic colors + 1 accent + neutrals (R-29):

| Role | ConsoleColor | Purpose (R-31) |
|---|---|---|
| **Accent** | `Cyan` | Brand title, section indicator, highlighted size totals, healthy disk meter fill. |
| **Positive / Reclaimed** | `Green` | Reclaimed bytes, completed step check (`✓`), positive disk delta. |
| **Warning / Attention** | `Yellow` | Dry-run badge, non-admin notice, locked/partial bytes, disk usage 70% to 84%. |
| **Critical / Error** | `Red` | Disk usage >= 85%, hard errors. |
| **Primary Text** | `White` | Target names, key numbers, headings. |
| **Secondary / Chrome** | `DarkGray` | Thin box frames, zero-byte results, elapsed time, paths, skipped notes. |

No rainbow section colors (v1.0 mixed Blue, DarkCyan, Magenta, Yellow, Cyan, Green arbitrarily). Every color carries a consistent semantic meaning.

## 4. Glyph Vocabulary

All glyphs are constructed via `[char]` codepoints in PowerShell 5.1 so UTF-8 rendering stays intact:
- Frame: `┌` `─` `┐` `│` `└` `┘` `├` `┤` (thin single-line box drawing; cleaner than heavy `━` or ASCII `+===+`)
- Progress / Disk Meter: `█` (filled) and `░` (empty) (high contrast, instant visual read)
- State markers (functional only, zero decorative emoji):
  - `✓` (`0x2713`) completed cleanly (Green)
  - `~` partial cleanup with locked files remaining (Yellow)
  - `·` (`0x00B7`) nothing to clean / 0 B (DarkGray)
  - `!` warning or error (Yellow / Red)
  - `▸` (`0x25B8`) category header marker (Cyan)

## 5. Layout Anatomy (86-char content width inside 92-col window)

1. **Header Bar (3 lines)**: Single thin frame showing `CLEANDISK v2.0`, mode tag (`LIVE`, `DRY RUN`, `SCAN`, `+DEEP`), privilege status (`ADMIN` or `USER`), and local timestamp on the right.
2. **Disk Health Before**: Compact aligned bars for `C:` and `D:` showing usage bar (`24` chars), percentage, used/total, and free space. Red bar if >= 85%, Yellow if >= 70%, Cyan otherwise.
3. **Execution Stream (Grouped by Category)**:
   - Category subheader: `  ▸ SYSTEM (12 targets)` with thin divider line.
   - While running: single-line in-place indicator (`  [04/38] Cleaning Chrome Cache ...`).
   - On completion: crisp tabular row:
     `  ✓ 04/38  Google Chrome Cache            1.24 GB    12 MB locked   0.4s`
     or for 0 B:
     `  · 05/38  Mozilla Firefox Cache              0 B                   0.0s`
4. **Summary Panel**:
   - Thin bordered box with category subtotals (only categories that ran), total reclaimed (or reclaimable in `-DryRun`), total locked/skipped bytes, total elapsed seconds.
   - **Disk Health After**: `C:` and `D:` bars again with explicit `(+X.XX GB free)` OS-measured delta.
   - **Top 5 Freed** (only shown when at least 1 target freed > 0 B): quick ranked list so the user immediately sees what took the most space.
   - Log file path footer.

## 6. UI States (R-27)

- **Empty / Nothing to clean**: Targets with 0 B render muted (`·`) and summary explicitly states `Nothing to reclaim (all targets already clean).`
- **Active / Loading**: Displays current step index, target name, and `Scanning...` or `Cleaning...` inline.
- **Partial / Locked**: Uses `~` in Yellow and prints the exact locked byte count so the user knows why files remained (e.g. browser or IDE currently open).
- **Non-Admin**: Shows clear Yellow notice in header and notes which system paths may require elevation.
- **Dry Run**: Persistent `[DRY RUN]` badge in header and summary (`Reclaimable` instead of `Reclaimed`, plus explicit note that zero files were modified).

## 7. Design Decision Log (R-31)

- **Why thin box drawing (`┌─┐`) instead of double `━` banners?** Thin lines reduce visual weight so numbers and disk bars become the focal point.
- **Why drop the background runspace spinner and `Start-Sleep` fill animation?** Removing artificial sleeps cuts execution latency by 5+ seconds and eliminates console cursor flicker in `conhost.exe`.
- **Why show both Freed and Locked columns?** Users previously saw "244 MB freed" for `npm-cache` while 147 MB remained on disk; surfacing locked bytes makes the output honest and actionable.
- **Why 92 columns?** Fits step index, 30-char target name, freed size, locked note, and timing on one line without wrapping.
