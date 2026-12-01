# =============================================================================
# Block 18  [ADMIN] CIM aus der Ferne
# =============================================================================
# [ADMIN] Braucht Block 15. Nur am Trainerrechner.
# New-CimSession öffnet eine CIM-Sitzung zum eigenen Rechner. Die Zeilen
# zeigen das Protokoll der Sitzung, den Typ des Ergebnisses und daneben die
# Zahl der PSSessions.

# Öffnet eine CIM-Sitzung zum eigenen Rechner über -ComputerName localhost.
$cimSession = New-CimSession -ComputerName localhost
# Gibt Rechner und Protokoll der CIM-Sitzung aus.
"CIM-Sitzung:    Rechner $($cimSession.ComputerName), Protokoll $($cimSession.Protocol)"

# Fragt über die CIM-Sitzung die Klasse Win32_OperatingSystem ab.
$operatingSystem = Get-CimInstance -CimSession $cimSession -ClassName Win32_OperatingSystem
# Gibt den ersten Typnamen des Ergebnisses aus.
"Typ:            $($operatingSystem.PSTypeNames[0])"
# Gibt den Rechner aus, den CIM an das Ergebnis hängt.
"PSComputerName: $($operatingSystem.PSComputerName)"
# Gibt den .NET-Typ von LastBootUpTime aus.
"LastBootUpTime: $($operatingSystem.LastBootUpTime.GetType().Name)"
# Fragt den Dienst WinRM über die Klasse Win32_Service ab, mit -Filter schon auf dem
# Rechner gefiltert, und gibt Name, Zustand und Startart aus.
Get-CimInstance -CimSession $cimSession -ClassName Win32_Service -Filter "Name='WinRM'" |
    ForEach-Object { "Dienst:         $($_.Name), $($_.State), Start $($_.StartMode)" }

# Zählt die offenen CIM-Sitzungen und daneben die PSSessions dieser Konsole.
"CIM-Sitzungen:  $(@(Get-CimSession).Count), PSSessions daneben: $(@(Get-PSSession).Count)"
# Schließt alle CIM-Sitzungen dieser Konsole.
Get-CimSession | Remove-CimSession
