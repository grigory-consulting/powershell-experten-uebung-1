# =============================================================================
# Block 11  Das Skriptblock-Protokoll lesen
# =============================================================================
# Zwei Skripte laufen in einer zweiten PowerShell, jedes mit einer Marke im
# Text. Im zweiten kommt zusätzlich das Wort Add-Type vor, nur als Text. Auf
# diesem Rechner ist keine Richtlinie für die Protokollierung eingeschaltet.
# Danach sucht der Block im Ereignisprotokoll von PowerShell nach den Marken.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur

# Erzeugt eine Marke aus Kursmarke- und acht Zeichen einer neuen GUID, eindeutig je Lauf.
$marker = "Kursmarke-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
# Schreibt das erste Skript, das nur die Marke mit dem Wort unauffaellig ausgibt.
Set-Content -LiteralPath (Join-Path $PWD 'protokoll-a.ps1') -Value "'$marker unauffaellig'" -Encoding utf8
# Schreibt das zweite Skript mit der Marke und dem Wort Add-Type in der Zeichenkette.
Set-Content -LiteralPath (Join-Path $PWD 'protokoll-b.ps1') -Value "'$marker auffaellig: Add-Type steht hier nur als Wort'" -Encoding utf8

# Merkt sich die Startzeit, damit die Suche nur Ereignisse ab jetzt liest.
$logStart = Get-Date
# Startet das erste Skript in einer zweiten PowerShell; $null = verwirft ihre Ausgabe.
$null = pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -File .\protokoll-a.ps1 2>&1
# Startet ebenso das zweite Skript.
$null = pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -File .\protokoll-b.ps1 2>&1
# Wartet, damit das Ereignisprotokoll mit dem Schreiben nachkommt.
Start-Sleep -Seconds 2

# Liest aus PowerShellCore/Operational die Ereignisse mit der Id 4104 ab der Startzeit;
# -ErrorAction SilentlyContinue unterdrückt die Meldung, wenn keines passt.
$logEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'PowerShellCore/Operational'; Id = 4104; StartTime = $logStart } -ErrorAction SilentlyContinue)
# Sucht nacheinander nach der Marke mit jedem der beiden Wörter.
foreach ($word in 'unauffaellig', 'auffaellig: Add-Type') {
    # Sammelt die Ereignisse, deren Text die Marke mit diesem Wort enthält.
    $found = @($logEvents | Where-Object { $_.Message -match "$marker $word" })
    # Gibt die Zahl der Treffer aus und, wenn es welche gibt, die Stufe des ersten Ereignisses.
    'Ereignisse 4104 zu "{0}": {1}{2}' -f $word, $found.Count, $(if ($found) { ", Stufe $($found[0].LevelDisplayName)" })
}
