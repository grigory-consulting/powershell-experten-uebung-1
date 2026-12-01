# =============================================================================
# Block 13  [ADMIN] Script Block Logging und Transcription per Richtlinie
# =============================================================================
# [ADMIN] Schaltet zwei Richtlinien in der Registry des Rechners ein und am
# Ende wieder aus. Nur am Trainerrechner.
# Mit der Richtlinie für Script Block Logging läuft das unauffällige Skript
# aus Block 11 noch einmal. Mit der Richtlinie für Transcription schreibt
# PowerShell danach eine Mitschrift in den Arbeitsordner.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur
# Liest die Marke aus dem unauffälligen Skript von Block 11, das erste Wort ohne Anführungszeichen.
$marker = (Get-Content -LiteralPath .\protokoll-a.ps1 -Raw).Split(' ')[0].Trim("'")

# Legt den Schlüssel fest, unter dem PowerShell 7 seine Richtlinien liest.
$policyRoot = 'HKLM:\Software\Policies\Microsoft\PowerShellCore'
# Legt den Ordner für die Mitschriften im Arbeitsordner fest.
$transcriptFolder = Join-Path $PWD 'mitschriften'
# Nimmt die Richtlinien im finally auch dann zurück, wenn ein Schritt scheitert.
try {
    # Legt den Schlüssel ScriptBlockLogging unter den Richtlinien von PowerShell 7 an.
    $null = New-Item -Path "$policyRoot\ScriptBlockLogging" -Force
    # Schaltet Script Block Logging für alle neu gestarteten PowerShell-Prozesse ein.
    Set-ItemProperty -Path "$policyRoot\ScriptBlockLogging" -Name EnableScriptBlockLogging -Value '1'

    # Merkt sich die Startzeit für die Suche im Protokoll.
    $logStart = Get-Date
    # Startet das unauffällige Skript aus Block 11 noch einmal in einer zweiten PowerShell.
    $null = pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -File .\protokoll-a.ps1 2>&1
    # Wartet, damit das Ereignisprotokoll mit dem Schreiben nachkommt.
    Start-Sleep -Seconds 2
    # Sucht ab der Startzeit die Ereignisse 4104, deren Text die Marke mit unauffaellig
    # enthält.
    $found = @(Get-WinEvent -FilterHashtable @{ LogName = 'PowerShellCore/Operational'; Id = 4104; StartTime = $logStart } -ErrorAction SilentlyContinue |
            Where-Object { $_.Message -match "$marker unauffaellig" })
    # Gibt die Zahl der Treffer aus und, wenn es welche gibt, die Stufe des ersten.
    'Ereignisse 4104 zu "unauffaellig" mit Richtlinie: {0}{1}' -f $found.Count, $(if ($found) { ", Stufe $($found[0].LevelDisplayName)" })

    # Legt den Schlüssel Transcription unter den Richtlinien an.
    $null = New-Item -Path "$policyRoot\Transcription" -Force
    # Schaltet die Mitschrift für alle neu gestarteten PowerShell-Prozesse ein.
    Set-ItemProperty -Path "$policyRoot\Transcription" -Name EnableTranscripting -Value 1
    # Lenkt die Mitschriften in den Ordner mitschriften im Arbeitsordner.
    Set-ItemProperty -Path "$policyRoot\Transcription" -Name OutputDirectory -Value $transcriptFolder
    # Schreibt in die Mitschrift zu jedem Befehl einen Kopf mit seiner Startzeit.
    Set-ItemProperty -Path "$policyRoot\Transcription" -Name EnableInvocationHeader -Value 1

    # Startet das unauffällige Skript noch einmal, diesmal mit beiden Richtlinien.
    $null = pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -File .\protokoll-a.ps1 2>&1
    # Sucht alle Dateien im Ordner der Mitschriften, auch in Unterordnern.
    $transcripts = @(Get-ChildItem -LiteralPath $transcriptFolder -Recurse -File -ErrorAction SilentlyContinue)
    # Gibt die Zahl der Mitschriften aus.
    "Mitschriften im Arbeitsordner: $($transcripts.Count)"
    # Zeigt die letzten acht Zeilen der zuletzt gefundenen Mitschrift.
    $transcripts | Select-Object -Last 1 | ForEach-Object { Get-Content -LiteralPath $_.FullName | Select-Object -Last 8 }
}
finally {
    # Beide Richtlinien wieder aus. Leere Schlüssel verschwinden mit.
    Remove-Item -Path "$policyRoot\ScriptBlockLogging", "$policyRoot\Transcription" -Recurse -Force -ErrorAction SilentlyContinue
    # Löscht auch den Schlüssel PowerShellCore, wenn er danach weder Unterschlüssel
    # noch Werte hat.
    if ((Test-Path -Path $policyRoot) -and -not (Get-ChildItem -Path $policyRoot) -and -not (Get-Item -Path $policyRoot).Property) {
        # Entfernt den leeren Schlüssel PowerShellCore.
        Remove-Item -Path $policyRoot -Force
    }
    # Prüft, ob der Schlüssel der Richtlinien noch existiert.
    "Richtlinienschlüssel noch vorhanden: $(Test-Path -Path $policyRoot)"
}
