function Get-ImportServiceOverview {
    <#
    .SYNOPSIS
        Liefert eine Übersicht über den Importdienst auf vielen Servern.

    .DESCRIPTION
        Fragt jeden genannten Server mit Get-ImportServiceStatus ab und gibt
        aus, was dieser Befehl liefert.

        Erste Fassung: Die Server kommen nacheinander an die Reihe.

    .PARAMETER ComputerName
        Namen der Server. Aus der Pipeline kommen Namen als Text oder Zeilen
        der Serverliste (Eigenschaft Name).

    .PARAMETER TimeoutSeconds
        Zeitlimit je Server in Sekunden. Standard ist 2.

    .EXAMPLE
        Import-Csv .\daten\server.csv -Delimiter ';' | Get-ImportServiceOverview

        Fragt alle Server der Liste ab.

    .INPUTS
        System.String

    .OUTPUTS
        PSCustomObject mit ComputerName, Status, QueueLength und ResponseMs.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('Name')]
        [string[]]$ComputerName,

        [ValidateRange(1, 60)]
        [int]$TimeoutSeconds = 2
    )

    begin {
        # Eine Übersicht braucht alle Namen. process sammelt sie nur,
        # abgefragt wird in end.
        $names = [System.Collections.Generic.List[string]]::new()
    }

    process {
        foreach ($name in $ComputerName) {
            $names.Add($name)
        }
    }

    end {
        foreach ($name in $names) {
            Get-ImportServiceStatus -ComputerName $name -TimeoutSeconds $TimeoutSeconds
        }
    }
}
