# =============================================================================
# Block 26  Aufräumen nach Hälfte B
# =============================================================================
# Schließt alle Sitzungen. [ADMIN] In einer Sitzung mit Adminrechten entfernt
# der Block außerdem den Endpunkt KursImport und das Modul KursJea und stellt
# WinRM, Listener, Firewallregeln und die Einstellung für lokale Konten auf
# den Stand aus winrm-vorher.json zurück. Endpunkte und Listener entfernt er
# nur, wenn es sie vor Block 15 nicht gab. War Remoting vorher schon
# eingeschaltet (WinRM lief, mit mindestens einem Listener), bleibt es
# eingeschaltet: kein Disable-PSRemoting. Zuletzt verschwinden die
# Arbeitsordner beider Hälften.

# Schließt alle Sitzungen dieser Konsole, über WinRM und über SSH.
Get-PSSession | Remove-PSSession
# Zählt die Sitzungen, die Get-PSSession danach noch kennt.
"Sitzungen:               $(@(Get-PSSession).Count)"

# Legt wie in Block 15 die Datei mit dem Stand von WinRM im Benutzerordner fest.
$winrmStateFile = "$HOME\winrm-vorher.json"
# Legt wie in Block 15 den Schlüssel mit LocalAccountTokenFilterPolicy fest.
$tokenKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'

# Nimmt WinRM und JEA nur mit dem Stand aus Block 15 zurück.
if (Test-Path -LiteralPath $winrmStateFile) {
    # Liest den Stand von vorher aus winrm-vorher.json als Objekt.
    $before = Get-Content -LiteralPath $winrmStateFile -Raw | ConvertFrom-Json
    # Legt wie in Block 24 den Ordner des Moduls KursJea fest.
    $jeaModule = Join-Path $env:ProgramFiles 'PowerShell\Modules\KursJea'
    # Hält fest, ob Remoting vorher an war: WinRM lief, und es gab mindestens einen Listener.
    $remotingBefore = $before.WinRMStatus -eq 'Running' -and @($before.Listeners).Count -gt 0

    # Entfernt Endpunkte und Listener nur, solange der Dienst WinRM läuft.
    if ((Get-Service -Name WinRM).Status -eq 'Running') {
        # Prüft, ob der Endpunkt KursImport aus Block 24 noch registriert ist.
        if (Get-PSSessionConfiguration -Name KursImport -ErrorAction SilentlyContinue) {
            # Entfernt den Endpunkt KursImport; -NoServiceRestart lässt WinRM dabei laufen.
            Unregister-PSSessionConfiguration -Name KursImport -Force -NoServiceRestart -WarningAction SilentlyContinue
        }
        # Entfernt jeden Endpunkt PowerShell.7*, den es vor Block 15 nicht gab, und meldet ihn.
        Get-PSSessionConfiguration -Name 'PowerShell.7*' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notin @($before.Plugins) } |
            ForEach-Object {
                # Hebt die Registrierung des Endpunkts auf, ohne WinRM neu zu starten.
                Unregister-PSSessionConfiguration -Name $_.Name -Force -NoServiceRestart -WarningAction SilentlyContinue
                # Meldet den entfernten Endpunkt.
                "Endpunkt $($_.Name) entfernt"
            }
        # Lässt Remoting eingeschaltet, wenn es das schon vor Block 15 war.
        if ($remotingBefore) {
            # Meldet, dass Remoting eingeschaltet bleibt.
            'Remoting war vor Block 15 schon eingeschaltet: kein Disable-PSRemoting.'
        }
        else {
            # Schaltet Remoting in PowerShell 7 wieder ab.
            Disable-PSRemoting -Force -WarningAction SilentlyContinue
            # Schaltet Remoting auch in Windows PowerShell 5.1 ab.
            & powershell.exe -NoProfile -Command 'Disable-PSRemoting -Force -WarningAction SilentlyContinue'
        }
        # Geht die Listener durch, die WinRM jetzt hat.
        Get-ChildItem -Path WSMan:\localhost\Listener | ForEach-Object {
            # Liest die Einstellungen des Listeners aus dem Laufwerk WSMan:.
            $settings = Get-ChildItem -Path "WSMan:\localhost\Listener\$($_.Name)"
            # Bildet den Namen Address+Transport für den Vergleich mit den Listenern
            # von vorher.
            $listenerId = '{0}+{1}' -f ($settings | Where-Object Name -eq 'Address').Value, ($settings | Where-Object Name -eq 'Transport').Value
            # Behält einen Listener, der schon vor Block 15 da war.
            if ($listenerId -in @($before.Listeners)) {
                # Meldet den Listener, der bleibt.
                "Listener $listenerId war vorher da und bleibt"
            }
            else {
                # Löscht einen Listener, den erst Block 15 angelegt hat.
                Remove-Item -Path "WSMan:\localhost\Listener\$($_.Name)" -Recurse -Force
                # Meldet den entfernten Listener.
                "Listener $listenerId entfernt"
            }
        }
    }
    # Prüft, ob das Modul KursJea aus Block 24 noch unter Program Files liegt.
    if (Test-Path -LiteralPath $jeaModule) {
        # Löscht das Modul samt Rollendatei.
        Remove-Item -LiteralPath $jeaModule -Recurse -Force
    }

    # Legt eine leere Hashtable für die Firewallregeln von vorher an.
    $knownRules = @{}
    # Trägt jede Regel aus winrm-vorher.json mit ihrem Zustand von vorher ein.
    foreach ($rule in $before.FirewallRules) {
        # Merkt sich zum Namen der Regel, ob sie eingeschaltet war.
        $knownRules[$rule.Name] = $rule.Enabled
    }
    # Geht die Firewallregeln WINRM-* durch, die es jetzt gibt.
    Get-NetFirewallRule -Name 'WINRM-*' -ErrorAction SilentlyContinue | ForEach-Object {
        # Schaltet eine Regel aus, die es vor Block 15 nicht gab oder die vorher aus war.
        if (-not $knownRules.ContainsKey($_.Name)) {
            # Schaltet die neue Regel aus; gelöscht wird sie nicht.
            Disable-NetFirewallRule -Name $_.Name
            # Meldet die ausgeschaltete Regel.
            "Firewallregel $($_.Name) gab es vorher nicht: ausgeschaltet"
        }
        elseif ($knownRules[$_.Name] -eq 'False' -and "$($_.Enabled)" -eq 'True') {
            # Schaltet eine Regel aus, die vorher aus war und jetzt an ist.
            Disable-NetFirewallRule -Name $_.Name
            # Meldet die wieder ausgeschaltete Regel.
            "Firewallregel $($_.Name) wieder ausgeschaltet"
        }
    }
    # Entfernt LocalAccountTokenFilterPolicy, wenn es den Wert vorher nicht gab.
    if ($null -eq $before.TokenFilter) {
        # Löscht den Wert; -ErrorAction SilentlyContinue, falls er schon fehlt.
        Remove-ItemProperty -Path $tokenKey -Name LocalAccountTokenFilterPolicy -ErrorAction SilentlyContinue
    }
    else {
        # Setzt den Wert von vorher wieder ein.
        Set-ItemProperty -Path $tokenKey -Name LocalAccountTokenFilterPolicy -Value $before.TokenFilter
    }
    # Hält den Dienst WinRM an, wenn er vorher nicht lief.
    if ($before.WinRMStatus -ne 'Running') {
        # Stoppt WinRM; -Force stoppt auch Dienste, die von WinRM abhängen.
        Stop-Service -Name WinRM -Force
    }
    # Setzt den Starttyp von WinRM auf den Wert von vorher.
    Set-Service -Name WinRM -StartupType $before.WinRMStartType

    # Gibt Zustand und Starttyp von WinRM nach dem Zurücknehmen aus.
    Get-Service -Name WinRM | ForEach-Object { "Dienst WinRM:            $($_.Status), Starttyp $($_.StartType)" }
    # Prüft, ob das Modul KursJea noch existiert.
    "Modul KursJea vorhanden: $(Test-Path -LiteralPath $jeaModule)"
    # Löscht winrm-vorher.json, damit ein späterer Block 15 den Stand neu schreibt.
    Remove-Item -LiteralPath $winrmStateFile -Force
}
else {
    # Meldet, dass ohne winrm-vorher.json nichts zurückzunehmen ist.
    'WinRM und JEA: keine Datei winrm-vorher.json (Block 15 nicht gelaufen oder schon aufgeräumt). Nichts zurückgenommen.'
}

# Wechselt in den Benutzerordner, damit keiner der Arbeitsordner in Gebrauch ist.
Set-Location -Path $HOME
# Löscht die Arbeitsordner beider Hälften mit allem, was die Blöcke darin angelegt haben.
Remove-Item -LiteralPath $HOME\kurs-signatur, $HOME\kurs-remoting -Recurse -Force -ErrorAction SilentlyContinue
# Zeigt, ob noch einer der beiden Arbeitsordner existiert.
"Arbeitsordner vorhanden: $((Test-Path -LiteralPath $HOME\kurs-signatur) -or (Test-Path -LiteralPath $HOME\kurs-remoting))"
