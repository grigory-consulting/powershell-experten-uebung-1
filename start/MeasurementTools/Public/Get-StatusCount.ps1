function Get-StatusCount {
    <#
    .SYNOPSIS
        Zählt die Messwerte vieler Dateien je Status.

    .DESCRIPTION
        Liest die Dateien mit Import-MeasurementFile und zählt über alle
        Dateien hinweg, wie oft jeder Status vorkommt. Je Status entsteht ein
        Objekt, sortiert nach dem Status:

          Status   OK, Ersatzwert oder Gestoert
          Count    Zahl der Messwerte mit diesem Status

        Erste Fassung: Die Dateien kommen nacheinander an die Reihe.

    .PARAMETER Path
        Pfade der Messwertdateien. Platzhalter sind erlaubt. Aus der Pipeline
        kommen Pfade als Text oder Dateiobjekte (Eigenschaft FullName).

    .EXAMPLE
        Get-ChildItem .\daten\messwerte\*.csv | Get-StatusCount

        Zählt über alle Messwertdateien.

    .INPUTS
        System.String

    .OUTPUTS
        PSCustomObject mit Status und Count.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('FullName')]
        [string[]]$Path
    )

    begin {
        # Gezählt wird über alle Dateien. process sammelt die Pfade nur,
        # gelesen wird in end.
        $files = [System.Collections.Generic.List[string]]::new()
    }

    process {
        foreach ($item in $Path) {
            foreach ($resolved in (Resolve-Path -Path $item)) {
                $files.Add($resolved.ProviderPath)
            }
        }
    }

    end {
        $counts = @{}

        foreach ($file in $files) {
            foreach ($measurement in (Import-MeasurementFile -Path $file)) {
                $counts[$measurement.Status]++
            }
        }

        foreach ($status in ($counts.Keys | Sort-Object)) {
            [pscustomobject]@{
                Status = $status
                Count  = [int]$counts[$status]
            }
        }
    }
}
