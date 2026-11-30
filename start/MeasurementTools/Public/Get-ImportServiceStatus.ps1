function Get-ImportServiceStatus {
    <#
    .SYNOPSIS
        Liefert den Stand des Importdienstes auf einem oder mehreren Servern.

    .DESCRIPTION
        Ersatz für eine Abfrage über das Netz: Die Server der Kursdaten sind
        erfunden und nicht erreichbar. Der Befehl fragt deshalb nichts ab. Er
        wartet je Server eine feste Zeit zwischen 0,3 und 1,2 Sekunden, die
        sich aus dem Namen ergibt, und liefert einen festen Stand. Jede
        Sitzung liefert für denselben Namen dieselben Werte.

        Je Server, der antwortet, gibt der Befehl ein Objekt aus:

          ComputerName   Name des Servers
          Status         Bereit oder Gestoert
          QueueLength    Zahl der Dateien, die auf den Import warten
          ResponseMs     Antwortzeit in Millisekunden

        Manche Server antworten nie. Für einen solchen Server wartet der
        Befehl bis zum Zeitlimit, schreibt dann einen Fehler in den
        Fehlerstrom und gibt kein Objekt aus. Dasselbe gilt für einen Server,
        dessen Antwortzeit über dem Zeitlimit liegt. Der Fehler bricht den
        Aufruf nicht ab: Die übrigen Server kommen danach an die Reihe.

        Mehrere Server fragt der Befehl nacheinander ab.

    .PARAMETER ComputerName
        Name eines oder mehrerer Server. Aus der Pipeline kommen Namen als
        Text oder Zeilen der Serverliste (Eigenschaft Name).

    .PARAMETER TimeoutSeconds
        Zeitlimit je Server in Sekunden. Standard ist 2.

    .EXAMPLE
        Get-ImportServiceStatus -ComputerName IMP-NORD-01

        Fragt einen Server ab.

    .EXAMPLE
        Import-Csv .\daten\server.csv -Delimiter ';' | Get-ImportServiceStatus

        Fragt alle Server der Liste nacheinander ab.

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

    process {
        foreach ($name in $ComputerName) {
            # Aus den Zeichen des Namens entsteht eine Prüfzahl. Aus ihr
            # ergeben sich Wartezeit und Stand: für denselben Namen immer
            # dieselben, unter Windows PowerShell 5.1 wie unter PowerShell 7.
            $checksum = 0
            $position = 0
            foreach ($character in $name.ToUpperInvariant().ToCharArray()) {
                $position++
                $checksum = ($checksum * 5 + [int]$character * $position) % 9973
            }

            $responseMs = 300 + ($checksum % 10) * 100
            $answers = ($checksum % 8) -ne 7

            if (-not $answers -or $responseMs -gt $TimeoutSeconds * 1000) {
                Start-Sleep -Seconds $TimeoutSeconds
                $exception = [System.TimeoutException]::new("$name antwortet nicht (Zeitlimit: $TimeoutSeconds s).")
                Write-Error -Exception $exception -Category OperationTimeout -ErrorId 'ImportServiceTimeout' -TargetObject $name
                continue
            }

            Start-Sleep -Milliseconds $responseMs

            $status = 'Bereit'
            if (($checksum % 7) -eq 6) {
                $status = 'Gestoert'
            }

            [pscustomobject]@{
                ComputerName = $name
                Status       = $status
                QueueLength  = [int]($checksum % 40)
                ResponseMs   = [int]$responseMs
            }
        }
    }
}
