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
        [int]$TimeoutSeconds = 2,

        [ValidateRange(1,64)]
        [int]$ThrottleLimit = 5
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

        # TODO: daraus For-Each-Object -Parallel 
        #foreach ($name in $names) {
        #    Get-ImportServiceStatus -ComputerName $name -TimeoutSeconds $TimeoutSeconds
        #}
        $position = 0
        $requests = foreach ($name in $names){
            [PSCustomObject]@{
                Position = $position;
                ComputerName = $name
            }
            $position++
        }
        
        $moduleBase = $MyInvocation.MyCommand.Module.ModuleBase
    $rows = $requests | ForEach-Object -ThrottleLimit $ThrottleLimit -Parallel {
    Import-Module -Name $using:moduleBase
    $request = $_
    try {
        $status = Get-ImportServiceStatus -ComputerName $request.ComputerName -TimeoutSeconds $using:TimeoutSeconds -ErrorAction Stop
        [pscustomobject]@{
            Position     = $request.Position
            ComputerName = $status.ComputerName
            Status       = $status.Status
            QueueLength  = $status.QueueLength
            ResponseMs   = $status.ResponseMs
        }
    }
    catch [System.TimeoutException] {
        [pscustomobject]@{
            Position     = $request.Position # Die Eingabe mitausgeben 
            ComputerName = $request.ComputerName
            Status       = 'Keine Antwort'
            QueueLength  = $null
            ResponseMs   = $null
        }
    }
}
$rows | Sort-Object -Property Position |
    Select-Object -Property ComputerName, Status, QueueLength, ResponseMs
    }
}
