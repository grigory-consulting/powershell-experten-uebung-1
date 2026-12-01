# =============================================================================
# Block 08  [ADMIN] Dem Herausgeber vertrauen: Speicher TrustedPublisher
# =============================================================================
# [ADMIN] Ändert den Vertrauensspeicher des Rechners. Nur am Trainerrechner.
# Dasselbe Zertifikat kommt zusätzlich in den Speicher TrustedPublisher.
# Danach starten das signierte und das geänderte Skript unter AllSigned.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur
# Holt das Zertifikat der Vorführung aus dem Speicher des Benutzers.
$certificate = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object Subject -eq 'CN=Kurs Signatur Vorfuehrung'
# Merkt sich den Pfad der exportierten Zertifikatsdatei aus Block 06.
$certificateFile = Join-Path $PWD 'kurs-signatur.cer'

# Legt dasselbe Zertifikat zusätzlich in Cert:\LocalMachine\TrustedPublisher.
$null = Import-Certificate -FilePath $certificateFile -CertStoreLocation Cert:\LocalMachine\TrustedPublisher
# Prüft, ob der Fingerabdruck jetzt in TrustedPublisher steht.
"In TrustedPublisher: $(Test-Path -LiteralPath "Cert:\LocalMachine\TrustedPublisher\$($certificate.Thumbprint)")"
# Gibt den Namen der Datei aus, die gleich startet.
'Get-Hello.ps1'
# Startet das signierte Skript unter AllSigned in einer zweiten PowerShell.
pwsh -NoProfile -NonInteractive -ExecutionPolicy AllSigned -File .\Get-Hello.ps1 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
# Gibt den Namen der geänderten Kopie aus.
'Get-Hello-geaendert.ps1'
# Startet danach die geänderte Kopie unter AllSigned.
pwsh -NoProfile -NonInteractive -ExecutionPolicy AllSigned -File .\Get-Hello-geaendert.ps1 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
