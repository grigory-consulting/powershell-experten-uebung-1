# =============================================================================
# Block 03  Signiert und unsigniert: der Status
# =============================================================================
# Ein zweites Skript bleibt ohne Signatur. Get-AuthenticodeSignature liest den
# Status beider Dateien.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur
# Merkt sich den Pfad des signierten Skripts aus Block 02.
$helloFile = Join-Path $PWD 'Get-Hello.ps1'

# Legt den Pfad des zweiten Skripts Ohne-Signatur.ps1 fest.
$plainFile = Join-Path $PWD 'Ohne-Signatur.ps1'
# Schreibt das zweite Skript, ebenfalls mit einer Zeile, und signiert es nicht.
Set-Content -LiteralPath $plainFile -Value "'Hallo ohne Signatur'" -Encoding utf8

# Liest die Signatur beider Dateien in einem Aufruf und gibt je Datei Namen und Status in
# zwei Spalten aus.
Get-AuthenticodeSignature -FilePath $plainFile, $helloFile |
    ForEach-Object { '{0,-24} {1}' -f (Split-Path -Leaf $_.Path), $_.Status }
