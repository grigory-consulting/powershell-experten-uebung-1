# =============================================================================
# Block 09  Execution Policy Restricted: eine Datei und zwei andere Wege
# =============================================================================
# Die Richtlinie Restricted für einen Prozess. Erst startet das unsignierte
# Skript als Datei. Dann kommt derselbe Inhalt über die Standardeingabe und
# danach als Text an Invoke-Expression.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur

# Gibt die Überschrift für den ersten Weg aus.
'--- als Datei'
# Startet das unsignierte Skript mit -File unter Restricted in einer zweiten PowerShell.
pwsh -NoProfile -NonInteractive -ExecutionPolicy Restricted -File .\Ohne-Signatur.ps1 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"

# Gibt die Überschrift für den zweiten Weg aus.
'--- über die Standardeingabe'
# Lässt cmd den Inhalt der Datei mit type über eine Pipe an pwsh geben; -Command - liest
# die Befehle von der Standardeingabe.
& cmd /c 'type Ohne-Signatur.ps1 | pwsh -NoProfile -NonInteractive -ExecutionPolicy Restricted -Command - 2>&1' | ForEach-Object { "  $_" }
# Gibt den Exitcode der zweiten PowerShell aus.
"  (Exitcode $LASTEXITCODE)"

# Gibt die Überschrift für den dritten Weg aus.
'--- als Text an Invoke-Expression'
# Startet eine zweite PowerShell unter Restricted, die den Text der Datei mit Get-Content
# -Raw liest und an Invoke-Expression gibt.
pwsh -NoProfile -NonInteractive -ExecutionPolicy Restricted -Command 'Invoke-Expression (Get-Content .\Ohne-Signatur.ps1 -Raw)' 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
