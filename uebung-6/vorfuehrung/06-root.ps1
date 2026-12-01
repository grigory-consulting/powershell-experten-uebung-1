# =============================================================================
# Block 06  [ADMIN] Dem Aussteller vertrauen: Speicher Root des Rechners
# =============================================================================
# [ADMIN] Ändert den Vertrauensspeicher des Rechners. Nur am Trainerrechner.
# Export-Certificate schreibt den öffentlichen Teil des Zertifikats in eine
# Datei, Import-Certificate legt ihn in den Speicher Root des Rechners. Danach
# der Status der signierten und der geänderten Datei.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur
# Holt das Zertifikat der Vorführung aus dem Speicher des Benutzers.
$certificate = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object Subject -eq 'CN=Kurs Signatur Vorfuehrung'
# Merkt sich den Pfad des signierten Skripts aus Block 02.
$helloFile = Join-Path $PWD 'Get-Hello.ps1'
# Merkt sich den Pfad des geänderten Skripts aus Block 04.
$changedFile = Join-Path $PWD 'Get-Hello-geaendert.ps1'

# Legt den Pfad der .cer-Datei im Arbeitsordner fest.
$certificateFile = Join-Path $PWD 'kurs-signatur.cer'
# Schreibt den öffentlichen Teil des Zertifikats in die Datei, ohne privaten Schlüssel.
$exported = Export-Certificate -Cert $certificate -FilePath $certificateFile
# Gibt Namen und Größe der exportierten Datei aus.
"Exportiert:      $($exported.Name), $($exported.Length) Bytes"

# Legt das Zertifikat aus der Datei in Cert:\LocalMachine\Root, den Stammspeicher des
# Rechners.
$null = Import-Certificate -FilePath $certificateFile -CertStoreLocation Cert:\LocalMachine\Root
# Prüft, ob der Fingerabdruck jetzt in Root steht.
"In Root:         $(Test-Path -LiteralPath "Cert:\LocalMachine\Root\$($certificate.Thumbprint)")"
# Liest den Status der signierten und der geänderten Datei noch einmal.
Get-AuthenticodeSignature -FilePath $helloFile, $changedFile |
    ForEach-Object { '{0,-24} {1}' -f (Split-Path -Leaf $_.Path), $_.Status }
