# =============================================================================
# Block 20  Eine Sitzung über SSH
# =============================================================================
# New-PSSession -HostName baut die Sitzung über ssh auf. Den Namen
# imp-nord-01 löst der Eintrag in ~\.ssh\config auf. Die Zeilen zeigen die
# Sitzung und was ein Befehl in ihr über seine Umgebung meldet.

# Öffnet mit -HostName eine Sitzung über SSH zum ersten Importserver, imp-nord-01, und
# gibt ihr den Namen nord.
$nord = New-PSSession -HostName 'imp-nord-01' -Name nord
# Gibt Rechner, Zustand, Endpunkt und Transport der Sitzung aus.
"Sitzung:        $($nord.ComputerName), Zustand $($nord.State), Endpunkt $($nord.ConfigurationName), Transport $($nord.Transport)"

# Lässt den Server ein Objekt mit Rechner, Benutzer, PowerShell, System und Ordner bauen
# und holt es zurück.
$environmentInfo = Invoke-Command -Session $nord -ScriptBlock {
    [pscustomobject]@{
        Rechner    = [Environment]::MachineName
        Benutzer   = [Environment]::UserName
        PowerShell = "$($PSVersionTable.PSVersion)"
        System     = $PSVersionTable.OS
        Ordner     = (Get-Location).Path
    }
}
# Gibt den Rechnernamen aus, den der Server selbst meldet.
"Rechner:        $($environmentInfo.Rechner)"
# Gibt das Konto aus, unter dem der Befehl auf dem Server lief.
"Benutzer:       $($environmentInfo.Benutzer)"
# Gibt die Version der PowerShell auf dem Server aus.
"PowerShell:     $($environmentInfo.PowerShell)"
# Gibt das Betriebssystem des Servers aus.
"System:         $($environmentInfo.System)"
# Gibt das Verzeichnis aus, in dem die Sitzung auf dem Server steht.
"Ordner:         $($environmentInfo.Ordner)"
# Gibt den ersten Typnamen des zurückgekommenen Objekts aus.
"Typ:            $($environmentInfo.PSTypeNames[0])"
# Listet die Eigenschaften, deren Name mit PS oder Runspace beginnt, durch Komma getrennt.
"Dazugekommen:   $(($environmentInfo.PSObject.Properties | Where-Object { $_.Name -match '^(PS|Runspace)' } | ForEach-Object { $_.Name }) -join ', ')"
