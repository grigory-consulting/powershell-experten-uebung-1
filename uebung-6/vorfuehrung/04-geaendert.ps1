# =============================================================================
# Block 04  Ein Leerzeichen mehr
# =============================================================================
# Eine Kopie des signierten Skripts bekommt im Text ein zweites Leerzeichen.
# Der Signaturblock am Ende bleibt, wie er ist. Danach der Status aller drei
# Dateien und die Meldung zur geänderten.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur
# Merkt sich den Pfad des signierten Skripts aus Block 02.
$helloFile = Join-Path $PWD 'Get-Hello.ps1'
# Merkt sich den Pfad des Skripts ohne Signatur aus Block 03.
$plainFile = Join-Path $PWD 'Ohne-Signatur.ps1'

# Legt den Pfad der geänderten Kopie fest.
$changedFile = Join-Path $PWD 'Get-Hello-geaendert.ps1'
# Liest das signierte Skript mit -Raw als eine Zeichenkette, samt Signaturblock.
$helloText = Get-Content -LiteralPath $helloFile -Raw
# Schreibt die Kopie mit einem zweiten Leerzeichen hinter Hallo; -NoNewline hängt kein
# Zeilenende an.
Set-Content -LiteralPath $changedFile -Value ($helloText -replace 'Hallo aus', 'Hallo  aus') -Encoding utf8 -NoNewline

# Liest die Signatur aller drei Dateien in einem Aufruf.
$signatures = Get-AuthenticodeSignature -FilePath $plainFile, $helloFile, $changedFile
# Gibt je Datei Namen und Status in zwei Spalten aus.
$signatures | ForEach-Object { '{0,-24} {1}' -f (Split-Path -Leaf $_.Path), $_.Status }
''
# Gibt die Meldung zur dritten Datei aus, der geänderten Kopie.
$signatures[2].StatusMessage
