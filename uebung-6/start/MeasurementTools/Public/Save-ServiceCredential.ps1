function Save-ServiceCredential {
    <#
    .SYNOPSIS
        Legt Anmeldedaten unter einem Namen als Datei ab.

    .DESCRIPTION
        Schreibt ein PSCredential mit Export-Clixml in die Datei <Name>.xml im
        Ablageordner. Get-ServiceCredential liest es unter demselben Namen
        wieder.

        Erste Fassung: Den Ablageordner muss es schon geben.

    .PARAMETER Name
        Name, unter dem die Anmeldedaten abgelegt werden. Erlaubt sind
        Buchstaben, Ziffern, Punkt, Unterstrich und Bindestrich.

    .PARAMETER Credential
        Die Anmeldedaten.

    .PARAMETER Path
        Ablageordner. Standard ist der Ordner MeasurementTools unter den
        lokalen Anwendungsdaten des Benutzers.

    .EXAMPLE
        Save-ServiceCredential -Name ImportDienst -Credential (Get-Credential svc-import)

        Fragt das Passwort ab und legt die Anmeldedaten unter ImportDienst ab.

    .OUTPUTS
        System.IO.FileInfo: die geschriebene Datei.
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidatePattern('^[\w.-]+$')]
        [string]$Name,

        [Parameter(Mandatory, Position = 1)]
        [pscredential]$Credential,

        [string]$Path = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'MeasurementTools')
    )

    $folder = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
    $file = Join-Path $folder "$Name.xml"

    $Credential | Export-Clixml -LiteralPath $file -ErrorAction Stop
    Get-Item -LiteralPath $file
}
