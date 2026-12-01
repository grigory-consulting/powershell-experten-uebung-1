function Get-SiteSummary {
    <#
    .SYNOPSIS
        Wertet Messwertdateien aus und liefert je Standort eine Zeile.

    .DESCRIPTION
        Ordnet die Dateien nach dem Standort im Dateinamen (der Teil vor dem
        ersten Unterstrich, zum Beispiel Nord in Nord_2026-11-23.csv) und
        schickt die Dateien eines Standorts durch Import-MeasurementFile,
        Test-Measurement und Get-MeasurementSummary. Je Standort entsteht ein
        Objekt:

          Site           Standort
          FileCount      Zahl der Dateien des Standorts
          RowCount       Zahl der Messwerte
          InvalidCount   Zahl der Messwerte, gegen die etwas spricht
          Sum            Summe der gültigen Werte
          ProcessId      Nummer des Prozesses, der den Standort ausgewertet hat

        Lässt sich eine Zeile einer Datei nicht lesen, gilt die Auswertung
        dieses Standorts als gescheitert: Eine Summe ohne die Zeile wäre zu
        klein. Der Befehl gibt für den Standort kein Objekt aus und schreibt
        einen Fehler in den Fehlerstrom, der den Standort als TargetObject
        trägt. Die übrigen Standorte wertet er trotzdem aus.

        Erste Fassung: Die Standorte kommen nacheinander an die Reihe, in der
        Sitzung, die den Befehl aufruft.

    .PARAMETER Path
        Pfade der Messwertdateien. Platzhalter sind erlaubt. Aus der Pipeline
        kommen Pfade als Text oder Dateiobjekte (Eigenschaft FullName).

    .EXAMPLE
        Get-ChildItem .\daten\messwerte\*.csv | Get-SiteSummary

        Wertet alle Messwertdateien aus: vier Zeilen.

    .EXAMPLE
        Get-SiteSummary -Path .\daten\messwerte\Nord_*.csv

        Wertet die Dateien eines Standorts aus.

    .INPUTS
        System.String

    .OUTPUTS
        PSCustomObject mit Site, FileCount, RowCount, InvalidCount, Sum und ProcessId.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('FullName')]
        [string[]]$Path,
        [switch]$UseJob
    )

    begin {
        # Die Aufteilung nach Standorten braucht alle Pfade. process sammelt
        # sie nur, ausgewertet wird in end.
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
        $sites = $files | Group-Object -Property { (Split-Path -Path $_ -Leaf).Split('_')[0] } | Sort-Object -Property Name

        if($UseJob){
            # 
            $moduleBase = $MyInvocation.MyCommand.Module.ModuleBase 
            $jobs = [System.Collections.Generic.List[object]]::new()
            try{
                foreach ($site in $sites){
                $sitePaths = @($site.Group)
                $job = Start-Job -Name "Standort $($site.Name)" -ScriptBlock {
                    Import-Module -Name $using:moduleBase 
                    Get-SiteSummary -Path $using:sitePaths
                }
                $jobs.Add($job)
            }
            $rows = $jobs | Receive-Job -Wait 
            $rows | Sort-Object -Property Site | Select-Object Site, FileCount, RowCount, InvalidCount, Sum, ProcessId

            }
            finally{
                $jobs | Remove-Job -Force 
            }

            return
        }

        foreach ($site in $sites) {
            try {
                $devices = @($site.Group | Import-MeasurementFile -ErrorAction Stop | Test-Measurement | Get-MeasurementSummary)
            }
            catch {
                $message = "Standort $($site.Name): Auswertung gescheitert. $($_.Exception.Message)"
                Write-Error -Message $message -Category InvalidData -ErrorId 'SiteSummaryFailed' -TargetObject $site.Name
                continue
            }

            $rowCount = 0
            $invalidCount = 0
            $sum = [decimal]0
            foreach ($device in $devices) {
                $rowCount += $device.Count
                $invalidCount += $device.InvalidCount
                $sum += [decimal]$device.Sum
            }

            [pscustomobject]@{
                Site         = $site.Name
                FileCount    = $site.Count
                RowCount     = $rowCount
                InvalidCount = $invalidCount
                Sum          = [double]$sum
                ProcessId    = $PID
            }
        }
    }
}
