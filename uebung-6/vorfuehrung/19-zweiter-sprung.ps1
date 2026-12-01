# =============================================================================
# Block 19  [ADMIN] Zweiter Sprung: aus der Sitzung weiter
# =============================================================================
# [ADMIN] Braucht Block 16. Nur am Trainerrechner.
# In der Sitzung aus Block 16 meldet whoami, wer dort arbeitet. Dann versucht
# derselbe Benutzer von dort aus zwei Dinge, die er am Rechner selbst darf:
# einen weiteren Remoting-Aufruf und den Zugriff auf eine Freigabe.

# Holt die Sitzung zum Endpunkt PowerShell.7 aus Block 16.
$coreSession = Get-PSSession -Name kern

# Schickt den Skriptblock in die Sitzung aus Block 16: Er meldet mit whoami das Konto dort
# und versucht dann einen weiteren Invoke-Command und den Zugriff auf \\localhost\C$.
Invoke-Command -Session $coreSession -ScriptBlock {
    "In der Sitzung angemeldet als: $(whoami)"
    try {
        "Weiter mit Invoke-Command:     $(Invoke-Command -ComputerName localhost -ScriptBlock { whoami } -ErrorAction Stop)"
    }
    catch {
        "Weiter mit Invoke-Command:     $($_.Exception.Message)"
    }
    try {
        "Freigabe \\localhost\C`$:        $(@(Get-ChildItem -Path '\\localhost\C$' -ErrorAction Stop).Count) Einträge"
    }
    catch {
        "Freigabe \\localhost\C`$:        $($_.Exception.Message)"
    }
}
# Greift zum Vergleich in dieser Konsole auf \\localhost\C$ zu und zählt die Einträge.
"Am Rechner selbst, Freigabe:   $(@(Get-ChildItem -Path '\\localhost\C$').Count) Einträge"
