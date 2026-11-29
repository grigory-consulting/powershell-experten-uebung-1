function Get-ImportErrorSummary {
    <#
    .SYNOPSIS
        Zählt die Fehlereinträge in den Logs der Importserver.

    .DESCRIPTION
        Jeder Importserver schreibt die Logs seines Dienstes nach
        /srv/import/logs. Der Befehl zählt über die übergebenen Sitzungen je
        Server die Einträge der Stufe ERROR.

        Erste Fassung: Die Sitzungen kommen nacheinander an die Reihe. Der
        Befehl holt alle Zeilen der Logs in die eigene Sitzung und zählt dort.

    .PARAMETER Session
        Offene Sitzungen zu den Importservern (New-PSSession).

    .EXAMPLE
        Get-ImportErrorSummary -Session $sessions

        Zählt die Fehlereinträge auf allen Servern der Sitzungen.

    .OUTPUTS
        PSCustomObject mit Server und ErrorCount.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [System.Management.Automation.Runspaces.PSSession[]]$Session
    )

    foreach ($current in $Session) {
        $name = Invoke-Command -Session $current -ScriptBlock { [Environment]::MachineName }
        $lines = Invoke-Command -Session $current -ScriptBlock {
            Get-Content -Path /srv/import/logs/*.log
        }

        [pscustomobject]@{
            Server     = $name
            ErrorCount = @($lines | Where-Object { $_ -match '\[ERROR\]' }).Count
        }
    }
}
