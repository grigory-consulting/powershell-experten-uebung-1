# =============================================================================
# Block 16  [ADMIN] Zwei Endpunkte: welche PowerShell antwortet
# =============================================================================
# [ADMIN] Braucht Block 15. Nur am Trainerrechner.
# Zwei Sitzungen von PowerShell 7 aus zum eigenen Rechner: die erste ohne
# Angabe eines Endpunkts, die zweite mit -ConfigurationName PowerShell.7. Jede
# meldet, welche PowerShell in ihr läuft.

# Legt einen Skriptblock an, der Version, Edition und Prozessnamen der PowerShell meldet,
# in der er läuft.
$describeShell = { "PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition)), Prozess $((Get-Process -Id $PID).ProcessName)" }

# Öffnet über WinRM eine Sitzung mit dem Namen standard zum eigenen Rechner, ohne
# -ConfigurationName.
$defaultSession = New-PSSession -ComputerName localhost -Name standard
# Gibt Endpunkt und Transport der ersten Sitzung aus.
"Sitzung 1: Endpunkt $($defaultSession.ConfigurationName), Transport $($defaultSession.Transport)"
# Führt den Skriptblock in der ersten Sitzung aus und gibt seine Meldung eingerückt aus.
"  $(Invoke-Command -Session $defaultSession -ScriptBlock $describeShell)"

# Öffnet eine zweite Sitzung mit dem Namen kern zum eigenen Rechner, mit dem Endpunkt
# PowerShell.7.
$coreSession = New-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 -Name kern
# Gibt Endpunkt und Transport der zweiten Sitzung aus.
"Sitzung 2: Endpunkt $($coreSession.ConfigurationName), Transport $($coreSession.Transport)"
# Führt denselben Skriptblock in der zweiten Sitzung aus.
"  $(Invoke-Command -Session $coreSession -ScriptBlock $describeShell)"
