# =============================================================================
# Block 22  Vier Sitzungen, ein Aufruf
# =============================================================================
# Drei weitere Sitzungen kommen dazu. Ein Aufruf von Invoke-Command geht an
# alle vier: Jeder Server zählt seine Messwertdateien und nennt die neueste.
# Die Zeilen zeigen die Reihenfolge der Sitzungen, die Reihenfolge der
# Antworten und die Antworten selbst.

# Holt die Sitzung zu imp-nord-01 aus Block 20.
$nord = Get-PSSession -Name nord

# Öffnet zu den drei übrigen Servern je eine Sitzung und stellt sie hinter die Sitzung aus
# Block 20.
$sessions = @($nord) + @('imp-sued-01', 'imp-west-01', 'imp-ost-01' | ForEach-Object { New-PSSession -HostName $_ })

# Schickt einen Aufruf an alle vier Sitzungen: Jeder Server zählt seine Messwertdateien,
# summiert ihre Bytes und nennt die neueste.
$inventory = Invoke-Command -Session $sessions -ScriptBlock {
    $files = Get-ChildItem -Path /srv/import/messwerte/*.csv
    [pscustomobject]@{
        Rechner = [Environment]::MachineName
        Dateien = $files.Count
        Bytes   = [long]($files | Measure-Object -Property Length -Sum).Sum
        Neueste = ($files | Sort-Object Name | Select-Object -Last 1).Name
    }
}

# Gibt die Server in der Reihenfolge der Sitzungen in $sessions aus.
"Sitzungen:        $(($sessions | ForEach-Object { $_.ComputerName }) -join ', ')"
# Gibt die Server in der Reihenfolge aus, in der ihre Antworten in $inventory stehen.
"Antworten kamen:  $(($inventory | ForEach-Object { $_.Rechner }) -join ', ')"
# Sortiert die Antworten nach Rechner und zeigt sie mit PSComputerName als Tabelle.
$inventory | Sort-Object Rechner | Format-Table Rechner, Dateien, Bytes, Neueste, PSComputerName -AutoSize
