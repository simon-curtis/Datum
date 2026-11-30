<img src="assets/icon/256.png" width="64" height="64" alt="">

# Datum

A desktop SQL client for PostgreSQL 14+ and SQL Server, Windows first, written in [Low](https://github.com/simon-curtis/lowlang).

## Install

In PowerShell:

```powershell
irm https://github.com/simon-curtis/Datum/releases/latest/download/install.ps1 | iex
```

This installs the latest release into `%LOCALAPPDATA%\Programs\Datum` and adds Datum to the Start menu. Datum keeps itself up to date from there. To uninstall:

```powershell
& ([scriptblock]::Create((irm https://github.com/simon-curtis/Datum/releases/latest/download/install.ps1))) -Uninstall
```

Uninstalling leaves your settings and history in `%APPDATA%\Datum`.

## Run from source

```
low run ./src/datum
```
