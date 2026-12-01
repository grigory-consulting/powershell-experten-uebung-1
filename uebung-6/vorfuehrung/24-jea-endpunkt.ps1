# =============================================================================
# Block 24  [ADMIN] Rolle und Endpunkt anlegen
# =============================================================================
# [ADMIN] Legt ein Modul mit einer Rollendatei unter Program Files an und
# registriert den Endpunkt KursImport. Braucht Block 15. Nur am
# Trainerrechner. Block 26 entfernt beides.
# Die Rolle ImportLeser erlaubt drei Dinge: Get-Service, Get-Content für
# Textdateien im Arbeitsordner und whoami.exe. Die Sitzungskonfiguration
# gibt die Rolle den Administratoren des Rechners und lässt die Sitzung unter
# einem virtuellen Konto laufen.

# Legt den Arbeitsordner der Hälfte B an, falls er fehlt.
$null = New-Item -ItemType Directory -Path $HOME\kurs-remoting -Force
# Wechselt in den Arbeitsordner der Hälfte B.
Set-Location -Path $HOME\kurs-remoting

# Legt den Ordner des Moduls KursJea unter Program Files\PowerShell\Modules fest.
$jeaModule = Join-Path $env:ProgramFiles 'PowerShell\Modules\KursJea'
# Legt den Pfad der Sitzungskonfiguration KursImport.pssc im Arbeitsordner fest.
$jeaConfigurationFile = Join-Path $PWD 'KursImport.pssc'

# Legt im Modul den Ordner RoleCapabilities an, in dem JEA Rollendateien sucht.
$null = New-Item -Path (Join-Path $jeaModule 'RoleCapabilities') -ItemType Directory -Force
# Legt ein Manifest an, damit der Ordner als Modul KursJea gilt.
New-ModuleManifest -Path (Join-Path $jeaModule 'KursJea.psd1') -ModuleVersion 0.1.0

# Sammelt die Angaben für die Rollendatei ImportLeser in einer Hashtable zum Splatten.
$role = @{
    # Legt die Rollendatei im Ordner RoleCapabilities des Moduls ab.
    Path                    = Join-Path $jeaModule 'RoleCapabilities\ImportLeser.psrc'
    # Gibt Get-Service frei und Get-Content nur mit einem Path, den ValidatePattern auf
    # Textdateien im Arbeitsordner begrenzt.
    VisibleCmdlets          = 'Get-Service', @{ Name = 'Get-Content'; Parameters = @{ Name = 'Path'; ValidatePattern = "^$([regex]::Escape($PWD.Path))\\[\w.-]+\.txt$" } }
    # Gibt whoami.exe als einziges externes Programm frei.
    VisibleExternalCommands = 'C:\Windows\System32\whoami.exe'
}
# Schreibt die Rollendatei ImportLeser.psrc aus den Angaben in $role.
New-PSRoleCapabilityFile @role

# Sammelt die Angaben für die Sitzungskonfiguration des Endpunkts.
$configuration = @{
    Path                = $jeaConfigurationFile
    SessionType         = 'RestrictedRemoteServer'
    # Lässt die Sitzung unter einem virtuellen Konto laufen, nicht unter dem des
    # Benutzers.
    RunAsVirtualAccount = $true
    # Schreibt jede Sitzung als Mitschrift in den Ordner jea-mitschriften.
    TranscriptDirectory = Join-Path $PWD 'jea-mitschriften'
    # Gibt die Rolle ImportLeser der Gruppe der Administratoren des Rechners.
    RoleDefinitions     = @{ 'BUILTIN\Administrators' = @{ RoleCapabilities = 'ImportLeser' } }
}
# Legt den Ordner für die Mitschriften an, den die Konfiguration nennt.
$null = New-Item -Path $configuration.TranscriptDirectory -ItemType Directory -Force
# Schreibt die Sitzungskonfiguration KursImport.pssc aus den Angaben in $configuration.
New-PSSessionConfigurationFile @configuration
# Prüft die Datei mit Test-PSSessionConfigurationFile.
"Konfigurationsdatei gültig: $(Test-PSSessionConfigurationFile -Path $jeaConfigurationFile)"

# Registriert den Endpunkt KursImport aus der Datei; das startet den Dienst WinRM neu.
$null = Register-PSSessionConfiguration -Name KursImport -Path $jeaConfigurationFile -Force -WarningAction SilentlyContinue
# Wartet, bis WinRM nach dem Neustart wieder Verbindungen annimmt.
Start-Sleep -Seconds 3
# Gibt Name, Sitzungstyp und virtuelles Konto des neuen Endpunkts aus.
Get-PSSessionConfiguration -Name KursImport |
    ForEach-Object { "Endpunkt:    $($_.Name), Typ $($_.SessionType), virtuelles Konto: $($_.RunAsVirtualAccount)" }
