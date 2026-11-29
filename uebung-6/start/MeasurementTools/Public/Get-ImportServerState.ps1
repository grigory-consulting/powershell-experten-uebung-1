function Get-ImportServerState {
    <#
    .SYNOPSIS
        Fragt den Stand des Importdienstes auf den Importservern ab.

    .DESCRIPTION
        Jeder Importserver führt den Stand seines Dienstes in der Datei
        /srv/import/dienst.json. Der Befehl liest diese Datei über die
        übergebenen Sitzungen.

        Erste Fassung: Die Sitzungen kommen nacheinander an die Reihe, und je
        Sitzung kommt der Text der Datei zurück.

    .PARAMETER Session
        Offene Sitzungen zu den Importservern (New-PSSession).

    .EXAMPLE
        Get-ImportServerState -Session $sessions

        Liest den Stand des Dienstes auf allen Servern der Sitzungen.

    .OUTPUTS
        System.String: je Sitzung der Text der Datei dienst.json.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [System.Management.Automation.Runspaces.PSSession[]]$Session
    )

    foreach ($current in $Session) {
        Invoke-Command -Session $current -ScriptBlock {
            Get-Content -LiteralPath /srv/import/dienst.json -Raw
        }
    }
}
