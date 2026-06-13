# 🧹 CleanDisk — by VinTheGreat

> **One-click Windows disk cleaner for Drive C & D**  
> Built with PowerShell — shows real-time progress & colored output in the terminal.

---

## ⚡ Quick Start

**Double-click file ini:**
```
CleanDisk - VinTheGreat.bat
```

Windows akan minta izin Administrator → klik **Yes** → cleanup berjalan otomatis.

---

## 📁 Struktur

```
CleanDisk/
│
├── CleanDisk - VinTheGreat.bat   ← Double-click ini untuk jalankan
├── CleanDisk.ps1                 ← Script utama (jangan dihapus)
│
└── logs/
    └── CleanupLog_YYYYMMDD_HHmm.txt   ← Log otomatis setelah cleanup
```

---

## 🗑️ Apa yang Dibersihkan

### Drive C (System)
| Target | Lokasi |
|--------|--------|
| Windows Temp Files | `C:\Windows\Temp` |
| User Temp Files | `%TEMP%` |
| Google Chrome Cache | `%LOCALAPPDATA%\Google\Chrome\...\Cache` |
| Microsoft Edge Cache | `%LOCALAPPDATA%\Microsoft\Edge\...\Cache` |
| Mozilla Firefox Cache | `%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*\cache2` |
| Windows Log Files | `C:\Windows\Logs\*.log` |
| Crash Dump Files | `%LOCALAPPDATA%\CrashDumps` |
| Windows Error Reports | `C:\ProgramData\Microsoft\Windows\WER` |
| Recent File Shortcuts | `%APPDATA%\Microsoft\Windows\Recent` |
| Internet Cache | `%LOCALAPPDATA%\Microsoft\Windows\INetCache` |
| Spotify Cache | `%LOCALAPPDATA%\Spotify\Storage` |
| Discord Cache | `%APPDATA%\discord\Cache` & `...\Code Cache` |
| npm Cache | `%APPDATA%\npm-cache` & `~\.npm` |
| pip Cache | `%LOCALAPPDATA%\pip\Cache` |
| NuGet Cache | `%LOCALAPPDATA%\NuGet\v3-cache` & `~\.nuget\packages` |
| Go Build Cache | `%LOCALAPPDATA%\go-build` |
| Windows Update Downloads | `C:\Windows\SoftwareDistribution\Download` |
| Windows Prefetch Cache | `C:\Windows\Prefetch` |
| Recycle Bin C | Drive C Recycle Bin |

### Drive D (Data)
| Target | Keterangan |
|--------|------------|
| `*.tmp` files | Semua file temp (kecuali folder software) |
| `.DS_Store` files | Sisa file dari macOS |
| Recycle Bin D | Drive D Recycle Bin |

### Opsional (tanya dulu)
| Target | Keterangan |
|--------|------------|
| Gradle Cache | `~\.gradle\caches` — hapus jika tidak aktif Android dev |

---

## 🚀 Mode Penggunaan

Bisa juga dijalankan manual lewat PowerShell:

```powershell
# Normal — minta konfirmasi sebelum mulai
.\CleanDisk.ps1

# Simulasi saja — tidak ada file yang dihapus
.\CleanDisk.ps1 -DryRun

# Otomatis — skip semua konfirmasi
.\CleanDisk.ps1 -Force

# Hanya bersihkan Drive C saja
.\CleanDisk.ps1 -SkipD

# Kombinasi
.\CleanDisk.ps1 -DryRun -Force
```

---

## 🖥️ Tampilan Terminal

```
  +============================================================+
  |     VinTheGreat  CLEANDISK  v1.0                          |
  |     Windows Disk Cleaner - Drive C & D                    |
  |                                        by VinTheGreat      |
  +============================================================+

  [OK] Running as Administrator - Full access granted.

  ----------------------------------------------------------
  DISK STATUS BEFORE CLEANUP
  ----------------------------------------------------------
  Drive C [########################--] 94%  6.10 GB free / 100.35 GB total
  Drive D [######################----] 85%  19.75 GB free / 136.15 GB total
  ----------------------------------------------------------

  +----------------------------------------------------------+
  | >> DRIVE C - System Cleanup
  +----------------------------------------------------------+

  [1/13] Windows Temp Files  (C:\Windows\Temp)
  [###---------------------------------] 8%
  >> Done -- Freed: 21.91 MB

  [2/13] User Temp Files
  [#####-------------------------------] 15%
  >> Done -- Freed: 184.72 MB

  ...

  +============================================================+
  |              CLEANUP COMPLETE!                             |
  +============================================================+

  Drive C [######################----] 89%  8.50 GB free (+1.4 GB reclaimed)
  Drive D [####################------] 83%  21.00 GB free (+1.25 GB reclaimed)

  TOTAL FREED : 3.38 GB

  Log saved : D:\CleanDisk\logs\CleanupLog_20260601_1156.txt

  ----------------------------------------------------------
                  by VinTheGreat - CleanDisk v1.0
  ----------------------------------------------------------
```

---

## 🛡️ Keamanan

Script ini **TIDAK** menyentuh:
- ❌ File sistem Windows yang aktif
- ❌ `Program Files` / `Program Files (x86)`
- ❌ Dokumen, foto, video milik user
- ❌ File Git (`.git/`)
- ❌ Database project (`.db`, `.sqlite`)
- ❌ APK / build output project
- ❌ `node_modules` milik software aktif (Adobe, dll)

---

## 📋 Requirement

- Windows 10 / 11
- PowerShell 5.1+ (sudah terinstall di Windows)
- Dijalankan sebagai **Administrator** (otomatis via `.bat`)

---

## 📝 Log

Setiap kali dijalankan, log disimpan otomatis di:
```
D:\CleanDisk\logs\CleanupLog_YYYYMMDD_HHmm.txt
```

Berisi: tanggal, mode, total freed, detail per step, dan status disk setelah cleanup.

---

<div align="center">

**Made with ❤️ by VinTheGreat**

</div>
