# =============================================================================
# Block 05  Dieselben drei Dateien starten: RemoteSigned und AllSigned
# =============================================================================
# Je Datei startet eine zweite PowerShell, erst mit der Ausführungsrichtlinie
# RemoteSigned, dann mit AllSigned. Die Richtlinie gilt nur für diesen einen
# Prozess.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur

# Geht die beiden Richtlinien nacheinander durch.
foreach ($policy in 'RemoteSigned', 'AllSigned') {
    # Gibt die Richtlinie als Überschrift aus.
    "--- $policy"
    # Startet je Richtlinie dieselben drei Dateien in fester Reihenfolge.
    foreach ($name in 'Ohne-Signatur.ps1', 'Get-Hello.ps1', 'Get-Hello-geaendert.ps1') {
        # Gibt den Namen der Datei aus, die gleich startet.
        $name
        # Startet die Datei mit -File in einer zweiten PowerShell; -ExecutionPolicy gilt nur
        # für diesen Prozess.
        pwsh -NoProfile -NonInteractive -ExecutionPolicy $policy -File .\$name 2>&1 | ForEach-Object { "  $_" }
        # Gibt den Exitcode der Kind-Shell aus.
        "  (Exitcode $LASTEXITCODE)"
    }
}
