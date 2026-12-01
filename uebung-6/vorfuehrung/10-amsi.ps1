# =============================================================================
# Block 10  AMSI: eine Zeichenkette, die erst zur Laufzeit entsteht
# =============================================================================
# Microsoft stellt eine Testzeichenkette bereit, die jeder Virenschutz als
# Schadcode meldet. Hier steht sie in drei Teilen und wird erst in der zweiten
# PowerShell zusammengesetzt und ausgeführt. Die Ausführungsrichtlinie ist
# Bypass. Der zweite Aufruf fängt den Fehler und gibt seine Kennung aus.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur

# Startet eine zweite PowerShell unter Bypass, die die drei Teile erst dort zusammensetzt
# und mit Invoke-Expression ausführt.
pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command 'Invoke-Expression (''AMSI Test Sample: '' + ''7e72c3ce-861b-4339-8740-'' + ''0ac1484c1386'')' 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
''
# Führt dasselbe in try aus; catch gibt FullyQualifiedErrorId und den Typ der Ausnahme aus.
pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command 'try { Invoke-Expression (''AMSI Test Sample: '' + ''7e72c3ce-861b-4339-8740-'' + ''0ac1484c1386'') } catch { $_.FullyQualifiedErrorId; $_.Exception.GetType().Name }' 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
