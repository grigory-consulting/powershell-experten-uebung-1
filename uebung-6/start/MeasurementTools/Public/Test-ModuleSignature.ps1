function Test-ModuleSignature {
    <#
    .SYNOPSIS
        Prüft die Signatur der Dateien eines Moduls.

    .DESCRIPTION
        Liest für die Dateien eines Modulordners die Authenticode-Signatur und
        meldet je Datei den Status.

        Erste Fassung: Geprüft werden das Manifest und das Skriptmodul im
        Stamm des Ordners (.psd1 und .psm1). Einen Vergleich mit einem
        erwarteten Zertifikat gibt es noch nicht.

        Der Befehl läuft nur unter Windows: Get-AuthenticodeSignature gibt es
        auf anderen Systemen nicht.

    .PARAMETER Path
        Ordner des Moduls.

    .EXAMPLE
        Test-ModuleSignature -Path .\arbeit\auslieferung\MeasurementTools

        Meldet den Status der Signatur für die Dateien des Moduls.

    .OUTPUTS
        PSCustomObject mit File und Status.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Path
    )

    $root = (Get-Item -LiteralPath $Path -ErrorAction Stop).FullName

    $files = Get-ChildItem -LiteralPath $root -File |
        Where-Object { $_.Extension -in '.psd1', '.psm1' } |
        Sort-Object Name

    foreach ($file in $files) {
        $signature = Get-AuthenticodeSignature -LiteralPath $file.FullName

        [pscustomobject]@{
            File   = $file.Name
            # Status ist ein Enum. Als Text bleibt der Name auch dort lesbar,
            # wo ein Enum zur Zahl würde (ConvertTo-Json).
            Status = [string]$signature.Status
        }
    }
}
