# Design Document: Enhanced Disk Cleanup (Pendekatan 1)

Date: 2026-06-13  
Status: Approved

## Overview
Expand the scope of the `CleanDisk` utility to clean additional system, developer, and popular application caches on Drive C. This ensures a more thorough cleanup while maintaining safety.

## New Cleanup Targets
The script will now support a total of 21 standard steps:

1. **Spotify Cache**: `$env:LOCALAPPDATA\Spotify\Storage`
2. **Discord Cache**: `$env:APPDATA\discord\Cache` and `$env:APPDATA\discord\Code Cache`
3. **npm Cache**: `$env:APPDATA\npm-cache` and `$env:USERPROFILE\.npm`
4. **pip Cache**: `$env:LOCALAPPDATA\pip\Cache`
5. **NuGet Cache**: `$env:LOCALAPPDATA\NuGet\v3-cache` and `$env:USERPROFILE\.nuget\packages`
6. **Go Build Cache**: `$env:LOCALAPPDATA\go-build`
7. **Windows Update Download**: `C:\Windows\SoftwareDistribution\Download`
8. **Windows Prefetch**: `C:\Windows\Prefetch`

## Implementation Details
- Update `$steps = 21` in `CleanDisk.ps1`.
- Add defensive path checks (e.g. `Test-Path`) for all new target folders to prevent runtime errors if applications are not installed.
- Ensure that the execution matches the exact syntax pattern of existing steps.
- Update `README.md` to document the new targets.
