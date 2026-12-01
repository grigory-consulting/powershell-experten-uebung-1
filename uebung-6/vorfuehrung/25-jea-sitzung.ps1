# =============================================================================
# Block 25  [ADMIN] In der eingeschränkten Sitzung
# =============================================================================
# [ADMIN] Braucht Block 24. Nur am Trainerrechner.
# Eine Sitzung zum Endpunkt KursImport. Die Zeilen zeigen, welche Befehle es
# dort gibt und wer dort arbeitet. Danach vier Versuche: eine Datei im
# erlaubten Ordner, eine Datei außerhalb, ein Befehl, den die Rolle nicht
# nennt, und eine Variable im Skriptblock.

# Wechselt in den Arbeitsordner der Hälfte B.
Set-Location -Path $HOME\kurs-remoting

# Legt die Probedatei jea-probe.txt im Arbeitsordner an.
Set-Content -LiteralPath (Join-Path $PWD 'jea-probe.txt') -Value 'Zeile aus der Datei'
# Öffnet eine Sitzung zum Endpunkt KursImport am eigenen Rechner.
$jeaSession = New-PSSession -ComputerName localhost -ConfigurationName KursImport

# Holt die Namen aller Befehle, die die Sitzung kennt, sortiert und durch Komma getrennt.
"Befehle in der Sitzung: $((Invoke-Command -Session $jeaSession -ScriptBlock { Get-Command } | Sort-Object Name | ForEach-Object { $_.Name }) -join ', ')"
# Gibt aus, unter welchem Konto whoami.exe in der Sitzung läuft.
"whoami:                 $(Invoke-Command -Session $jeaSession -ScriptBlock { whoami.exe })"
# Fragt in der Sitzung den Dienst WinRM ab und gibt seinen Zustand aus.
"Dienst WinRM:           $((Invoke-Command -Session $jeaSession -ScriptBlock { Get-Service -Name WinRM }).Status)"

# Legt den Pfad der Probedatei für den ersten Versuch fest.
$allowedFile = Join-Path $PWD 'jea-probe.txt'
# Versucht, die Probedatei im Arbeitsordner in der Sitzung zu lesen.
try {
    # Reicht den Pfad mit $using: in den Skriptblock; -ErrorAction Stop lässt catch greifen.
    "Datei im Arbeitsordner: $(Invoke-Command -Session $jeaSession -ScriptBlock { Get-Content -Path $using:allowedFile } -ErrorAction Stop)"
}
catch {
    # Gibt bei einem Fehler dessen Meldung aus.
    "Datei im Arbeitsordner: $($_.Exception.Message)"
}
# Versucht, eine Datei außerhalb des Arbeitsordners zu lesen.
try {
    # Liest C:\Windows\win.ini in der Sitzung, mit -ErrorAction Stop.
    "Datei außerhalb:        $(Invoke-Command -Session $jeaSession -ScriptBlock { Get-Content -Path C:\Windows\win.ini } -ErrorAction Stop)"
}
catch {
    # Gibt bei einem Fehler dessen Meldung aus.
    "Datei außerhalb:        $($_.Exception.Message)"
}
# Versucht einen Befehl, den die Rolle nicht nennt.
try {
    # Ruft Get-Process in der Sitzung auf und zählt die Prozesse.
    "Get-Process:            $(@(Invoke-Command -Session $jeaSession -ScriptBlock { Get-Process } -ErrorAction Stop).Count) Prozesse"
}
catch {
    # Gibt bei einem Fehler dessen Meldung aus.
    "Get-Process:            $($_.Exception.Message)"
}
# Versucht, im Skriptblock eine Variable zu setzen und zu lesen.
try {
    # Schickt einen Skriptblock mit Zuweisung und Ausgabe von $x in die Sitzung.
    "Variable im Block:      $(Invoke-Command -Session $jeaSession -ScriptBlock { $x = 1; $x } -ErrorAction Stop)"
}
catch {
    # Gibt bei einem Fehler dessen Meldung aus.
    "Variable im Block:      $($_.Exception.Message)"
}

# Schließt die Sitzung zum Endpunkt KursImport.
Remove-PSSession -Session $jeaSession
# Zählt die Dateien im Ordner jea-mitschriften.
"Mitschriften der Sitzung: $(@(Get-ChildItem -LiteralPath (Join-Path $PWD 'jea-mitschriften') -Recurse -File).Count)"
