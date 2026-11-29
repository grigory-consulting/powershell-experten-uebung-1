function Get-ServiceCredential {
    <#
    .SYNOPSIS
        Liest Anmeldedaten, die Save-ServiceCredential abgelegt hat.

    .DESCRIPTION
        Liest die Datei <Name>.xml aus dem Ablageordner mit Import-Clixml und
        gibt das PSCredential zurück.

        Erste Fassung: Was Import-Clixml meldet, geht unverändert an den
        Aufrufer.

    .PARAMETER Name
        Name, unter dem die Anmeldedaten abgelegt sind.

    .PARAMETER Path
        Ablageordner. Standard ist der Ordner MeasurementTools unter den
        lokalen Anwendungsdaten des Benutzers.

    .EXAMPLE
        $credential = Get-ServiceCredential -Name ImportDienst

        Liest die Anmeldedaten, die unter ImportDienst abgelegt sind.

    .OUTPUTS
        System.Management.Automation.PSCredential
    #>
    [CmdletBinding()]
    [OutputType([pscredential])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidatePattern('^[\w.-]+$')]
        [string]$Name,

        [string]$Path = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'MeasurementTools')
    )

    $folder = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
    $file = Join-Path $folder "$Name.xml"

    Import-Clixml -LiteralPath $file
}
