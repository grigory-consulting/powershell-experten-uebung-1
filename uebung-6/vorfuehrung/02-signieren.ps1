# =============================================================================
# Block 02  Ein Skript signieren
# =============================================================================
# Ein Skript mit einer Zeile. Set-AuthenticodeSignature signiert es mit dem
# Zertifikat aus Block 01. Die Zeilen zeigen die Rückgabe des Befehls und die
# Datei vorher und nachher.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur
# Holt das Zertifikat der Vorführung aus dem Speicher des Benutzers.
$certificate = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object Subject -eq 'CN=Kurs Signatur Vorfuehrung'

# Legt den Pfad des Skripts Get-Hello.ps1 im Arbeitsordner fest.
$helloFile = Join-Path $PWD 'Get-Hello.ps1'
# Schreibt das Skript mit einer einzigen Zeile, einer Zeichenkette, in UTF-8.
Set-Content -LiteralPath $helloFile -Value "'Hallo aus einem signierten Skript'" -Encoding utf8
# Zählt die Zeilen vor dem Signieren; @() macht auch aus einer einzelnen Zeile ein Array.
"Zeilen vorher:  $(@(Get-Content -LiteralPath $helloFile).Count)"

# Signiert die Datei mit dem Zertifikat aus Block 01 und dem Hashverfahren SHA256.
$signature = Set-AuthenticodeSignature -FilePath $helloFile -Certificate $certificate -HashAlgorithm SHA256

# Gibt den Status der neuen Signatur aus, wie Set-AuthenticodeSignature ihn zurückmeldet.
"Status:         $($signature.Status)"
# Gibt die Meldung zum Status aus.
"Meldung:        $($signature.StatusMessage)"
# Gibt den Betreff des Zertifikats aus, mit dem signiert wurde.
"Signiert von:   $($signature.SignerCertificate.Subject)"

# Liest die signierte Datei Zeile für Zeile ein.
$helloLines = @(Get-Content -LiteralPath $helloFile)
# Zählt die Zeilen nach dem Signieren.
"Zeilen nachher: $($helloLines.Count)"
''
# Zeigt die ersten vier Zeilen und kürzt jede, die länger als 60 Zeichen ist.
$helloLines | Select-Object -First 4 | ForEach-Object { if ($_.Length -gt 60) { $_.Substring(0, 60) + ' ...' } else { $_ } }
# Markiert die ausgelassenen Zeilen in der Mitte.
'...'
# Zeigt die letzte Zeile der Datei.
$helloLines | Select-Object -Last 1
