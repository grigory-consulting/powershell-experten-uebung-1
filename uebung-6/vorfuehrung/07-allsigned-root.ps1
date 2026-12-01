# =============================================================================
# Block 07  [ADMIN] AllSigned: Aussteller vertraut, Herausgeber noch nicht
# =============================================================================
# [ADMIN] Braucht Block 06. Nur am Trainerrechner.
# Das signierte Skript startet noch einmal unter AllSigned, in einer
# PowerShell, die nicht nachfragen kann.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur

# Startet das signierte Skript unter AllSigned in einer zweiten PowerShell mit
# -NonInteractive.
pwsh -NoProfile -NonInteractive -ExecutionPolicy AllSigned -File .\Get-Hello.ps1 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
