# =============================================================================
# Block 17  [ADMIN] Getrennte Sitzung
# =============================================================================
# [ADMIN] Braucht Block 15. Nur am Trainerrechner.
# Eine Sitzung bekommt einen Namen und eine Variable. Disconnect-PSSession
# trennt sie. Eine zweite PowerShell, ein eigener Prozess, sucht die Sitzung,
# verbindet sich mit ihr und liest die Variable.

# Öffnet eine Sitzung mit dem Namen Kursdienst zum Endpunkt PowerShell.7.
$workSession = New-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 -Name Kursdienst
# Setzt in der Sitzung die Variable $answer.
Invoke-Command -Session $workSession -ScriptBlock { $answer = 42 }
# Trennt die Sitzung und gibt Name, Zustand und Verfügbarkeit des Objekts aus, das
# Disconnect-PSSession zurückgibt.
Disconnect-PSSession -Session $workSession | ForEach-Object { "Nach dem Trennen: $($_.Name), Zustand $($_.State), Verfügbarkeit $($_.Availability)" }

# Gibt die Überschrift für die Ausgabe des zweiten Prozesses aus.
'Zweiter Prozess:'
# Startet eine zweite PowerShell: Sie listet mit Get-PSSession die Sitzungen am Endpunkt,
# verbindet sich mit Connect-PSSession mit Kursdienst, liest $answer und entfernt die
# Sitzung.
pwsh -NoProfile -NonInteractive -Command 'Get-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 | ForEach-Object { ''gefunden: '' + $_.Name + '', Zustand '' + $_.State }; $r = Connect-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 -Name Kursdienst; ''Wert aus der Sitzung: '' + (Invoke-Command -Session $r -ScriptBlock { $answer }); Remove-PSSession $r' 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
