# =============================================================================
# Block 15  [ADMIN] WinRM und PowerShell-Remoting einschalten
# =============================================================================
# [ADMIN] Startet den Dienst WinRM, legt einen Listener an und öffnet die
# Firewall. Nur am Trainerrechner. Block 26 stellt den Stand von vorher
# wieder her: Er steht dafür in der Datei winrm-vorher.json in Ihrem
# Benutzerordner, dazu die Endpunkte und Listener, die es vorher schon gab (die Namen
# der Schlüssel unter HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WSMAN,
# lesbar auch bei gestopptem Dienst).
# Enable-PSRemoting läuft einmal in PowerShell 7 und einmal in Windows
# PowerShell 5.1. Danach zeigen die Zeilen den Dienst, die Endpunkte und den
# Listener.

# Legt die Datei für den Stand von WinRM vor Block 15 im Benutzerordner fest.
$winrmStateFile = "$HOME\winrm-vorher.json"
# Legt den Schlüssel fest, unter dem LocalAccountTokenFilterPolicy steht.
$tokenKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
# Legt den Schlüssel fest, unter dem WinRM Endpunkte und Listener in der Registry führt.
$wsmanKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WSMAN'

# Schreibt den Stand nur beim ersten Lauf, damit ein zweiter Lauf ihn nicht überschreibt.
if (-not (Test-Path -LiteralPath $winrmStateFile)) {
    # Liest Zustand und Starttyp des Dienstes WinRM.
    $winrmService = Get-Service -Name WinRM
    # Speichert den Stand als JSON: Dienst, Einstellung für lokale Konten, Firewallregeln,
    # Endpunkte und Listener.
    [ordered]@{
        # Hält den Zustand des Dienstes als Text.
        WinRMStatus    = "$($winrmService.Status)"
        # Hält den Starttyp des Dienstes als Text.
        WinRMStartType = "$($winrmService.StartType)"
        # Hält den Wert von LocalAccountTokenFilterPolicy oder $null, wenn er fehlt.
        TokenFilter    = (Get-ItemProperty -Path $tokenKey -Name LocalAccountTokenFilterPolicy -ErrorAction SilentlyContinue).LocalAccountTokenFilterPolicy
        # Hält Name und Zustand jeder Firewallregel WINRM-*, die es schon gibt.
        FirewallRules  = @(Get-NetFirewallRule -Name 'WINRM-*' -ErrorAction SilentlyContinue | ForEach-Object { @{ Name = $_.Name; Enabled = "$($_.Enabled)" } })
        # Hält die Namen der Endpunkte, die die Registry schon führt.
        Plugins        = @(Get-ChildItem -Path "$wsmanKey\Plugin" -ErrorAction SilentlyContinue | ForEach-Object PSChildName)
        # Hält die Namen der Listener aus der Registry.
        Listeners      = @(Get-ChildItem -Path "$wsmanKey\Listener" -ErrorAction SilentlyContinue | ForEach-Object PSChildName)
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $winrmStateFile -Encoding utf8
}

# Schaltet in PowerShell 7 Remoting ein; -SkipNetworkProfileCheck lässt das auch bei einem
# öffentlichen Netzwerkprofil zu.
Enable-PSRemoting -SkipNetworkProfileCheck -Force -WarningAction SilentlyContinue
# Ruft Enable-PSRemoting auch in Windows PowerShell 5.1 auf, für deren Endpunkte;
# $null = verwirft die Ausgabe.
$null = & powershell.exe -NoProfile -Command 'Enable-PSRemoting -SkipNetworkProfileCheck -Force 3>&1 2>&1 | Out-String'

# Gibt Zustand und Starttyp des Dienstes WinRM aus.
Get-Service -Name WinRM | ForEach-Object { "Dienst WinRM: $($_.Status), Starttyp $($_.StartType)" }
# Listet jeden Endpunkt mit der Version der PowerShell, die er startet.
Get-PSSessionConfiguration | ForEach-Object { 'Endpunkt {0,-32} PowerShell {1}' -f $_.Name, $_.PSVersion }
# Geht die Listener im Laufwerk WSMan: durch.
Get-ChildItem -Path WSMan:\localhost\Listener | ForEach-Object {
    # Liest von jedem Listener die Einstellungen Transport, Port und Address.
    $settings = Get-ChildItem -Path "WSMan:\localhost\Listener\$($_.Name)" | Where-Object { $_.Name -in 'Transport', 'Port', 'Address' }
    # Gibt die drei Einstellungen eines Listeners in einer Zeile aus.
    "Listener:     $(($settings | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ', ')"
}
# Gibt den Wert von TrustedHosts des WinRM-Clients in Hochkommas aus.
"TrustedHosts: '$((Get-Item -Path WSMan:\localhost\Client\TrustedHosts).Value)'"
