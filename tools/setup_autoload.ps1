# LJFC V8.5 auto-load setup (user-level, no administrator needed)
# 1) writes acaddoc.lsp into the user AutoCAD Support folder
# 2) registers ljfc.lsp in the APPLOAD Startup Suite for every AutoCAD profile
# Pure ASCII to avoid code page issues in Windows PowerShell 5.1.
param(
  [string]$SupportDir = ""
)
$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($SupportDir)) {
  $SupportDir = Join-Path $env:APPDATA "Autodesk\AutoCAD 2022\R24.1\chs\Support"
}
$lsp = Join-Path $SupportDir "ljfc.lsp"
if (-not (Test-Path -LiteralPath $lsp)) {
  Write-Host "[ERROR] ljfc.lsp not found in $SupportDir"
  exit 1
}
$lspFwd = $lsp.Replace("\", "/")

$acaddoc = @"
;;; LJFC V8.5 auto-load (user-level Support folder), runs on every drawing open.
;;; Keep this file and ljfc.lsp / ljfc.dcl in the same folder.
;;; To disable: delete this file and remove ljfc.lsp from APPLOAD Startup Suite.
;;; Pure ASCII on purpose (no encoding issues on any AutoCAD locale).
(setq ljfc-autoload-file "$lspFwd")
(cond
  ((not (findfile ljfc-autoload-file))
   (princ "\n[LJFC] ljfc.lsp not found, skipped."))
  ((and (boundp '*ljfc-version*) (equal *ljfc-version* "V8.5"))
   (princ "\n[LJFC] V8.5 already loaded."))
  (T
   (if (load ljfc-autoload-file nil)
     (princ (strcat "\n[LJFC] " *ljfc-version* " auto-loaded. Type LJFC to start."))
     (princ "\n[LJFC] load failed."))))
(princ)
"@
$acaddocPath = Join-Path $SupportDir "acaddoc.lsp"
[System.IO.File]::WriteAllText($acaddocPath, ($acaddoc -replace "`r`n", "`n"), (New-Object System.Text.ASCIIEncoding))

$count = 0
$root = "HKCU:\Software\Autodesk\AutoCAD\R24.1"
if (Test-Path $root) {
  foreach ($ver in Get-ChildItem $root) {
    $profiles = Join-Path $ver.PSPath "Profiles"
    if (-not (Test-Path $profiles)) { continue }
    foreach ($p in Get-ChildItem $profiles) {
      $startup = Join-Path $p.PSPath "Dialogs\Appload\Startup"
      if (-not (Test-Path $startup)) { New-Item -Path $startup -Force | Out-Null }
      New-ItemProperty -LiteralPath $startup -Name "NumStartup" -Value "1" -PropertyType String -Force | Out-Null
      New-ItemProperty -LiteralPath $startup -Name "1Startup" -Value $lsp -PropertyType String -Force | Out-Null
      Write-Host ("[OK] Startup Suite -> " + $p.PSChildName)
      $count++
    }
  }
}

Write-Host ("[OK] acaddoc.lsp written: " + $acaddocPath)
if ($count -eq 0) { Write-Host "[WARN] No AutoCAD R24.1 profile found in registry; only acaddoc.lsp was set." }
exit 0
