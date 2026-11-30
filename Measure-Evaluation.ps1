#Requires -Version 5.1

<#
.SYNOPSIS
    Misst vier Aufrufe der Auswertung, jeden in einem frisch gestarteten PowerShell-Prozess.

.DESCRIPTION
    Werkzeug für Aufgabe 4. Gemessen werden diese vier Aufrufe aus dem Modul
    MeasurementTools, alle mit denselben Dateien:

      Get-SiteSummary
      Get-SiteSummary -UseJob
      Get-StatusCount
      Get-StatusCount -ThrottleLimit <n>

    Für jeden Aufruf startet das Skript einen neuen PowerShell-Prozess, lädt
    dort das Modul und führt den Aufruf zweimal hintereinander aus. So hat
    jeder Aufruf dieselben Bedingungen, und kein Aufruf profitiert davon, dass
    ein anderer vor ihm gelaufen ist.

    Gemessen wird nur die Dauer des Aufrufs: nicht der Start von PowerShell
    und nicht das Laden des Moduls. Die Ergebnisse der Aufrufe verwirft das
    Skript.

    Je Aufruf entsteht ein Objekt:

      Command         der gemessene Aufruf
      Files           Zahl der Dateien, die in den Aufruf gehen
      FirstSeconds    Dauer des ersten Aufrufs im neuen Prozess
      SecondSeconds   Dauer desselben Aufrufs direkt danach
      Note            leer, oder die Meldung, wenn der Aufruf gescheitert ist

.PARAMETER Repeat
    Wie oft der Bestand hintereinander in die Auswertung geht. Mit 1 sind es
    die 36 Dateien, mit 4 dieselben Dateien viermal, also 144.

.PARAMETER ThrottleLimit
    Wert für Get-StatusCount -ThrottleLimit. Standard ist 4.

.PARAMETER ModuleRoot
    Ordner des Moduls. Standard ist start\MeasurementTools neben diesem Skript.

.PARAMETER DataPath
    Ordner mit den Messwertdateien. Standard ist daten\messwerte neben diesem
    Skript.

.PARAMETER CommandIndex
    Nur für den Aufruf des Skripts durch sich selbst: Nummer des Aufrufs, der
    in diesem Prozess gemessen wird.

.EXAMPLE
    .\Measure-Evaluation.ps1

    Misst die vier Aufrufe mit den 36 Dateien des Bestands.

.EXAMPLE
    .\Measure-Evaluation.ps1 -Repeat 4

    Misst die vier Aufrufe mit dem vierfachen Bestand.

.OUTPUTS
    PSCustomObject mit Command, Files, FirstSeconds, SecondSeconds und Note.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 32)]
    [int]$Repeat = 1,

    [ValidateRange(1, 64)]
    [int]$ThrottleLimit = 4,

    [string]$ModuleRoot = (Join-Path (Join-Path $PSScriptRoot 'start') 'MeasurementTools'),

    [string]$DataPath = (Join-Path (Join-Path $PSScriptRoot 'daten') 'messwerte'),

    [ValidateRange(-1, 3)]
    [int]$CommandIndex = -1
)

$ErrorActionPreference = 'Stop'

# Die vier Aufrufe. Jeder Skriptblock bekommt die Pfade der Dateien.
$commands = @(
    @{ Text = 'Get-SiteSummary'; Call = { param($Path) Get-SiteSummary -Path $Path } }
    @{ Text = 'Get-SiteSummary -UseJob'; Call = { param($Path) Get-SiteSummary -Path $Path -UseJob } }
    @{ Text = 'Get-StatusCount'; Call = { param($Path) Get-StatusCount -Path $Path } }
    @{ Text = "Get-StatusCount -ThrottleLimit $ThrottleLimit"; Call = { param($Path) Get-StatusCount -Path $Path -ThrottleLimit $ThrottleLimit } }
)

$invariant = [cultureinfo]::InvariantCulture

if ($CommandIndex -ge 0) {
    # Dieser Zweig läuft im neu gestarteten Prozess: Modul laden, den einen
    # Aufruf zweimal messen, beide Zeiten als eine Zeile Text ausgeben.
    try {
        Import-Module -Name $ModuleRoot -Force
        $files = @(Get-ChildItem -LiteralPath $DataPath -Filter '*.csv' | Sort-Object -Property Name | ForEach-Object { $_.FullName })
        $paths = @(foreach ($round in 1..$Repeat) { $files })

        $seconds = foreach ($round in 1, 2) {
            $watch = [System.Diagnostics.Stopwatch]::StartNew()
            $null = & $commands[$CommandIndex].Call $paths
            $watch.Stop()
            $watch.Elapsed.TotalSeconds.ToString('F2', $invariant)
        }
        'TIME;{0};{1};{2}' -f $paths.Count, $seconds[0], $seconds[1]
    }
    catch {
        'FAIL;{0}' -f ($_.Exception.Message -replace '\s+', ' ')
    }
    return
}

if (-not (Test-Path -LiteralPath $DataPath)) {
    throw "Keine Messwertdateien unter '$DataPath'. Erzeugen Sie die Daten mit .\New-CourseData.ps1."
}

# Dieselbe PowerShell, in der das Skript gerade läuft.
$shellPath = (Get-Process -Id $PID).Path

foreach ($index in 0..($commands.Count - 1)) {
    $arguments = @(
        '-NoProfile', '-File', $PSCommandPath
        '-CommandIndex', $index
        '-Repeat', $Repeat
        '-ThrottleLimit', $ThrottleLimit
        '-ModuleRoot', $ModuleRoot
        '-DataPath', $DataPath
    )
    $line = @(& $shellPath @arguments) | Where-Object { $_ -match '^(TIME|FAIL);' } | Select-Object -Last 1
    $fields = "$line".Split(';')

    $row = [ordered]@{
        Command       = $commands[$index].Text
        Files         = $null
        FirstSeconds  = $null
        SecondSeconds = $null
        Note          = ''
    }
    if ($fields[0] -eq 'TIME') {
        $row.Files = [int]$fields[1]
        $row.FirstSeconds = [double]::Parse($fields[2], $invariant)
        $row.SecondSeconds = [double]::Parse($fields[3], $invariant)
    }
    elseif ($fields[0] -eq 'FAIL') {
        $row.Note = "$line".Substring(5)
    }
    else {
        $row.Note = 'Der gestartete Prozess hat kein Ergebnis geliefert.'
    }
    [pscustomobject]$row
}
