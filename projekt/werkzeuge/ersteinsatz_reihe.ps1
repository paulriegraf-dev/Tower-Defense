# Erst-Einsatz-Reihe: werkzeuge/ersteinsatztest.gd fuer alle Helden x Perspektiven x Modi, je in einem frischen
# Godot-Prozess mit frischem Benutzerordner (sonst waere nichts mehr "das erste Mal").
#   powershell -File werkzeuge/ersteinsatz_reihe.ps1 [-Godot <exe>] [-Protokoll <datei>] [-OhneCache] [-Nur "brakk ego classic"]
# -Katalog: TD_KATALOG=1, neu gesehene Shader-Merkmale landen in assets/vorwaermen/ (danach committen).
# -OhneCache: Shader-Cache des NVIDIA-Treibers aus - jede Uebersetzung kostet wie im Browser.
# Fenstertests teilen sich mit anderen Sitzungen die Sperrdatei .claude/fenstertest.lock (im Hauptordner).
param(
	[string]$Godot = "C:\Users\pauli\Documents\asperite\Godot engine\Godot_v4.7.2-stable_win64_console.exe",
	[string]$Protokoll = "",
	[switch]$OhneCache,
	[switch]$Katalog,
	[string]$Nur = ""
)
$projekt = Split-Path -Parent $PSScriptRoot
$haupt = (git -C $projekt rev-parse --path-format=absolute --git-common-dir) -replace '[\\/]\.git$', ''
$sperre = Join-Path $haupt ".claude\fenstertest.lock"
if ($Protokoll -eq "") { $Protokoll = Join-Path $env:TEMP "ersteinsatz.txt" }
$faelle = @(
	"brakk ego classic", "brakk schulter classic", "sonde7 ego classic", "sonde7 schulter classic",
	"irrtuermer ego classic", "irrtuermer schulter classic", "paul schulter classic",
	"brakk ego uebung", "sonde7 ego uebung", "irrtuermer schulter uebung", "paul schulter uebung",
	"brakk ego befehl24", "brakk schulter befehl24", "brakk ego bossarena",
	"scharf ego bossarena", "gunner ego bossarena", "plasma schulter bossarena", "sonde ego bossarena"
)
if ($Nur -ne "") { $faelle = $Nur -split "," | ForEach-Object { $_.Trim() } }
$fehl = 0
foreach ($fall in $faelle) {
	while ((Test-Path $sperre) -and ((Get-Date) - (Get-Item $sperre).LastWriteTime).TotalMinutes -lt 20) { Start-Sleep -Seconds 10 }
	Set-Content -Path $sperre -Value "ersteinsatztest $fall $(Get-Date -Format HH:mm)"
	try {
		$app = Join-Path $env:TEMP ("td_ersteinsatz_" + [guid]::NewGuid().ToString("N").Substring(0, 8))
		New-Item -ItemType Directory -Force $app | Out-Null
		$env:APPDATA = $app
		$env:TD_OFFLINE = "1"
		$env:TD_KEIN_MAUSFANG = "1"
		if ($Katalog) { $env:TD_KATALOG = "1" } else { Remove-Item Env:TD_KATALOG -ErrorAction SilentlyContinue }
		if ($OhneCache) { $env:__GL_SHADER_DISK_CACHE = "0" } else { Remove-Item Env:__GL_SHADER_DISK_CACHE -ErrorAction SilentlyContinue }
		$a = @("--path", "`"$projekt`"", "-s", "werkzeuge/ersteinsatztest.gd", "--") + ($fall -split " ") + @("`"$Protokoll`"")
		$p = Start-Process -FilePath $Godot -ArgumentList $a -PassThru -NoNewWindow
		$null = $p.Handle   # sonst liefert ExitCode nach WaitForExit nichts
		try { $p.PriorityClass = "BelowNormal" } catch {}
		if (-not $p.WaitForExit(480000)) { $p.Kill(); Add-Content $Protokoll "ERSTEINSATZ FEHL $fall - abgebrochen (Zeit)"; $fehl++ }
		elseif ($p.ExitCode -ne 0) { $fehl++ }
		Remove-Item -Recurse -Force $app -ErrorAction SilentlyContinue
	} finally {
		Remove-Item $sperre -ErrorAction SilentlyContinue
	}
}
Write-Output "REIHE $(if ($fehl -eq 0) { 'OK' } else { 'FEHL' }): $fehl von $($faelle.Count) Faellen mit Haengern - Protokoll $Protokoll"
exit $fehl
