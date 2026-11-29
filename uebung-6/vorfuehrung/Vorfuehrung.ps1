#Requires -Version 7.0
<#
    Vorführung zu Übung 6: Signatur, Schutzschichten und Remoting.

    Zwei Hälften. Hälfte A gehört zu Signatur und Sicherheitsarchitektur,
    Hälfte B zum Remoting. Sieben Abschnitte, 27 Blöcke:

      Hälfte A
      Abschnitt 1   Zertifikat und Signatur                Block 01 bis 03
      Abschnitt 2   Eine Datei ändern                      Block 04 und 05
      Abschnitt 3   Vertrauen herstellen                   Block 06 bis 08
      Abschnitt 4   Schutzschichten                        Block 09 bis 14

      Hälfte B
      Abschnitt 5   WinRM am Trainerrechner                Block 15 bis 19
      Abschnitt 6   SSH zum Kursserver                     Block 20 bis 23
      Abschnitt 7   JEA: ein eingeschränkter Endpunkt      Block 24 bis 26

    So arbeiten Sie damit
    ---------------------
    Datei in VS Code öffnen, integrierte Konsole aufmachen. Je Block: die
    Zeilen vom Blockkopf bis vor den nächsten Blockkopf markieren und F8
    drücken. Block 00 läuft immer zuerst, auch vor Hälfte B.

    Was die Blöcke brauchen
    -----------------------
    Windows und PowerShell 7. Die Blöcke 20 bis 23 laufen auch unter Linux
    und macOS.

    Blöcke mit dem Vermerk [ADMIN] ändern Einstellungen des Rechners:
    Vertrauensspeicher des Rechners, WinRM, Richtlinien, einen Endpunkt. Sie
    brauchen eine PowerShell, die "Als Administrator" gestartet ist, und
    laufen nur am Trainerrechner. In jeder anderen Sitzung melden sie das
    und ändern nichts. Block 14 und Block 26 nehmen alles wieder zurück.

    Die Blöcke 20 bis 23 brauchen die vier Einträge der Kursserver in
    ~\.ssh\config (Vorlage: vorgabe\ssh-config-kursserver.txt) und ein Konto
    dort. Bei der Anmeldung mit Passwort fragt ssh in Block 20 einmal, in
    Block 21 zweimal und in Block 22 dreimal.

    Die Vorführung legt den Ordner arbeit neben dieser Datei an und im
    Speicher Cert:\CurrentUser\My ein Zertifikat mit dem Betreff
    CN=Kurs Signatur Vorfuehrung. Block 14 entfernt beides.
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Block 17 und Block 21 setzen Variablen in einer entfernten Sitzung und lesen sie in einem zweiten Aufruf.')]
param()

# =============================================================================
# Block 00  Vorbereitung
# =============================================================================
# Legt die Pfade fest, legt den Arbeitsordner neu an und stellt fest, ob die
# Sitzung unter Windows und mit Adminrechten läuft.

# Notfalls hier den Ordner dieser Datei von Hand eintragen. Bleibt die Zeile
# leer, ermitteln die Zeilen darunter den Ordner selbst.
$demoRoot = ''

# $PSScriptRoot ist nur gesetzt, wenn die Datei als Ganzes läuft. Bei F8 kennt
# die PowerShell-Erweiterung von VS Code die Datei im aktiven Tab.
if (-not $demoRoot -and $PSScriptRoot) {
    # Übernimmt den Ordner, aus dem die Datei als Ganzes gestartet wurde.
    $demoRoot = $PSScriptRoot
}
# Fragt sonst die PowerShell-Erweiterung von VS Code nach der Datei im aktiven Tab.
if (-not $demoRoot) {
    # Liest $psEditor, das nur die PowerShell-Erweiterung von VS Code anlegt; fehlt es,
    # bleibt $editor wegen -ErrorAction SilentlyContinue ohne Meldung leer.
    $editor = Get-Variable -Name psEditor -ValueOnly -ErrorAction SilentlyContinue
    # Nimmt den Weg über den Editor nur, wenn die Erweiterung da ist.
    if ($editor) {
        # Nimmt den Ordner der Datei, die im aktiven Tab von VS Code offen ist.
        $demoRoot = Split-Path -Parent $editor.GetEditorContext().CurrentFile.Path
    }
}
# Bricht ab, wenn keiner der beiden Wege einen Ordner geliefert hat.
if (-not $demoRoot) {
    # Beendet die Auswahl mit einem Fehler, damit kein Block in einem falschen Ordner arbeitet.
    throw 'Ordner der Vorführung nicht erkannt. Tragen Sie ihn oben in $demoRoot von Hand ein.'
}

# Legt den Pfad des Arbeitsordners arbeit neben der Vorführung fest.
$workRoot = Join-Path $demoRoot 'arbeit'
# Räumt einen Arbeitsordner aus einem früheren Lauf ab, samt Inhalt.
if (Test-Path -LiteralPath $workRoot) {
    # Löscht den alten Ordner mit allen Dateien darin ohne Rückfrage.
    Remove-Item -LiteralPath $workRoot -Recurse -Force
}
# Legt den Arbeitsordner leer neu an; $null = verwirft das Objekt, das New-Item zurückgibt.
$null = New-Item -Path $workRoot -ItemType Directory -Force

# Legt den Betreff fest, an dem Block 01 und Block 14 das Zertifikat der Vorführung erkennen.
$demoSubject = 'CN=Kurs Signatur Vorfuehrung'
# Legt die Namen der vier Importserver fest, die der Eintrag in ~\.ssh\config auflöst.
$courseServers = 'imp-nord-01', 'imp-sued-01', 'imp-west-01', 'imp-ost-01'

# Geht zunächst von einer Sitzung ohne Adminrechte aus, auch unter Linux und macOS.
$isElevated = $false
# Prüft die Adminrechte nur unter Windows, wo es WindowsIdentity gibt.
if ($IsWindows) {
    # Holt die Windows-Identität des Kontos, unter dem diese PowerShell läuft.
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    # Fragt, ob das Token dieser Sitzung die Rolle Administrator trägt, die PowerShell also
    # "Als Administrator" gestartet ist.
    $isElevated = ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
# Legt den Satz fest, den jeder Block mit [ADMIN] ohne Adminrechte ausgibt.
$adminNotice = 'Dieser Block braucht eine PowerShell "Als Administrator" und läuft nur am Trainerrechner. Nichts geändert.'

# Definiert Invoke-ChildShell, mit der die Blöcke 05 bis 17 eine zweite PowerShell starten.
function Invoke-ChildShell {
    # Startet eine zweite PowerShell, nicht interaktiv und ohne Profil, im
    # Arbeitsordner. Gibt ihre Ausgabe und ihren Exitcode aus.
    param(
        [string]$Arguments,
        [string]$Executable = 'pwsh'
    )

    # Wechselt in den Arbeitsordner, damit relative Pfade wie .\Get-Hello.ps1 dort gelten.
    Push-Location -LiteralPath $workRoot
    # Kehrt über finally in jedem Fall in den Ordner von vorher zurück.
    try {
        # Startet die zweite PowerShell über cmd /c; mit 2>&1 landet auch ihre Fehlerausgabe
        # in $output.
        $output = & cmd /c "$Executable -NoProfile -NonInteractive $Arguments 2>&1"
        # Rückt jede Zeile der zweiten PowerShell um zwei Leerzeichen ein.
        $output | ForEach-Object { "  $_" }
        # Gibt den Exitcode aus, den $LASTEXITCODE nach dem Aufruf von cmd hält.
        "  (Exitcode $LASTEXITCODE)"
    }
    finally {
        # Kehrt in den Ordner zurück, der vor Push-Location galt.
        Pop-Location
    }
}

# Zeigt, ob der Arbeitsordner jetzt existiert.
"Arbeitsordner angelegt: $(Test-Path -LiteralPath $workRoot)"
# Gibt die Version der PowerShell aus, in der die Vorführung läuft.
"PowerShell:             $($PSVersionTable.PSVersion)"
# Zeigt, ob die Sitzung unter Windows läuft.
"Windows:                $([bool]$IsWindows)"
# Zeigt, ob die Sitzung Adminrechte hat; davon hängen die Blöcke mit [ADMIN] ab.
"Mit Adminrechten:       $isElevated"


# #############################################################################
# Hälfte A
# Abschnitt 1: Zertifikat und Signatur
# #############################################################################

# =============================================================================
# Block 01  Ein Zertifikat zum Signieren anlegen
# =============================================================================
# New-SelfSignedCertificate legt im Speicher des Benutzers ein Zertifikat für
# die Verwendung "Code Signing" an, gültig für zwei Monate. Die Zeilen zeigen,
# was im Zertifikat steht. Reste eines früheren Laufs verschwinden vorher.

# Sucht im Speicher des Benutzers Zertifikate mit dem Betreff der Vorführung und löscht sie
# mit -DeleteKey samt der Datei des privaten Schlüssels.
Get-ChildItem -Path Cert:\CurrentUser\My |
    Where-Object { $_.Subject -eq $demoSubject } |
    ForEach-Object { Remove-Item -Path "Cert:\CurrentUser\My\$($_.Thumbprint)" -DeleteKey }

# Legt das Zertifikat an: -Type CodeSigningCert setzt die Verwendung Code Signing, -NotAfter
# das Ablaufdatum.
$certificate = New-SelfSignedCertificate -Type CodeSigningCert -Subject $demoSubject -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddMonths(2)

# Gibt den .NET-Typ aus, den New-SelfSignedCertificate zurückgibt.
"Typ:                 $($certificate.GetType().FullName)"
# Gibt den Betreff aus, also den Inhaber des Zertifikats.
"Betreff:             $($certificate.Subject)"
# Gibt den Aussteller aus, der das Zertifikat unterschrieben hat.
"Aussteller:          $($certificate.Issuer)"
# Zeigt, ob zum Zertifikat ein privater Schlüssel im Speicher liegt.
"Privater Schlüssel:  $($certificate.HasPrivateKey)"
# Listet die erweiterten Schlüsselverwendungen, durch Semikolon getrennt.
"Verwendung:          $($certificate.EnhancedKeyUsageList -join '; ')"
# Gibt Verfahren und Länge des öffentlichen Schlüssels aus.
"Schlüssel:           $($certificate.PublicKey.Oid.FriendlyName) $($certificate.PublicKey.Key.KeySize)"
# Gibt das Verfahren aus, mit dem der Aussteller das Zertifikat signiert hat.
"Signaturalgorithmus: $($certificate.SignatureAlgorithm.FriendlyName)"
# Berechnet die Tage bis NotAfter; [int] rundet sie auf eine ganze Zahl.
"Gültig für Tage:     $([int]($certificate.NotAfter - (Get-Date)).TotalDays)"
# Prüft über das Laufwerk Cert:, ob der Fingerabdruck im Speicher des Benutzers steht.
"Im Speicher:         $(Test-Path -LiteralPath "Cert:\CurrentUser\My\$($certificate.Thumbprint)")"


# =============================================================================
# Block 02  Ein Skript signieren
# =============================================================================
# Ein Skript mit einer Zeile. Set-AuthenticodeSignature signiert es mit dem
# Zertifikat aus Block 01. Die Zeilen zeigen die Rückgabe des Befehls und die
# Datei vorher und nachher.

# Legt den Pfad des Skripts Get-Hello.ps1 im Arbeitsordner fest.
$helloFile = Join-Path $workRoot 'Get-Hello.ps1'
# Schreibt das Skript mit einer einzigen Zeile, einer Zeichenkette, in UTF-8.
Set-Content -LiteralPath $helloFile -Value "'Hallo aus einem signierten Skript'" -Encoding utf8
# Zählt die Zeilen vor dem Signieren; @() macht auch aus einer einzelnen Zeile ein Array.
"Zeilen vorher:  $(@(Get-Content -LiteralPath $helloFile).Count)"

# Signiert die Datei mit dem Zertifikat aus Block 01 und dem Hashverfahren SHA256.
$signature = Set-AuthenticodeSignature -FilePath $helloFile -Certificate $certificate -HashAlgorithm SHA256

# Gibt den Status der neuen Signatur aus, wie Set-AuthenticodeSignature ihn zurückmeldet.
"Status:         $($signature.Status)"
# Gibt die Meldung zum Status aus.
"Meldung:        $($signature.StatusMessage)"
# Gibt den Betreff des Zertifikats aus, mit dem signiert wurde.
"Signiert von:   $($signature.SignerCertificate.Subject)"

# Liest die signierte Datei Zeile für Zeile ein.
$helloLines = @(Get-Content -LiteralPath $helloFile)
# Zählt die Zeilen nach dem Signieren.
"Zeilen nachher: $($helloLines.Count)"
''
# Zeigt die ersten vier Zeilen und kürzt jede, die länger als 60 Zeichen ist.
$helloLines | Select-Object -First 4 | ForEach-Object { if ($_.Length -gt 60) { $_.Substring(0, 60) + ' ...' } else { $_ } }
# Markiert die ausgelassenen Zeilen in der Mitte.
'...'
# Zeigt die letzte Zeile der Datei.
$helloLines | Select-Object -Last 1


# =============================================================================
# Block 03  Signiert und unsigniert: der Status
# =============================================================================
# Ein zweites Skript bleibt ohne Signatur. Get-AuthenticodeSignature liest den
# Status beider Dateien.

# Legt den Pfad des zweiten Skripts Ohne-Signatur.ps1 fest.
$plainFile = Join-Path $workRoot 'Ohne-Signatur.ps1'
# Schreibt das zweite Skript, ebenfalls mit einer Zeile, und signiert es nicht.
Set-Content -LiteralPath $plainFile -Value "'Hallo ohne Signatur'" -Encoding utf8

# Liest die Signatur beider Dateien in einem Aufruf und gibt je Datei Namen und Status in
# zwei Spalten aus.
Get-AuthenticodeSignature -FilePath $plainFile, $helloFile |
    ForEach-Object { '{0,-24} {1}' -f (Split-Path -Leaf $_.Path), $_.Status }


# #############################################################################
# Abschnitt 2: Eine Datei ändern
# #############################################################################

# =============================================================================
# Block 04  Ein Leerzeichen mehr
# =============================================================================
# Eine Kopie des signierten Skripts bekommt im Text ein zweites Leerzeichen.
# Der Signaturblock am Ende bleibt, wie er ist. Danach der Status aller drei
# Dateien und die Meldung zur geänderten.

# Legt den Pfad der geänderten Kopie fest.
$changedFile = Join-Path $workRoot 'Get-Hello-geaendert.ps1'
# Liest das signierte Skript mit -Raw als eine Zeichenkette, samt Signaturblock.
$helloText = Get-Content -LiteralPath $helloFile -Raw
# Schreibt die Kopie mit einem zweiten Leerzeichen hinter Hallo; -NoNewline hängt kein
# Zeilenende an.
Set-Content -LiteralPath $changedFile -Value ($helloText -replace 'Hallo aus', 'Hallo  aus') -Encoding utf8 -NoNewline

# Liest die Signatur aller drei Dateien in einem Aufruf.
$signatures = Get-AuthenticodeSignature -FilePath $plainFile, $helloFile, $changedFile
# Gibt je Datei Namen und Status in zwei Spalten aus.
$signatures | ForEach-Object { '{0,-24} {1}' -f (Split-Path -Leaf $_.Path), $_.Status }
''
# Gibt die Meldung zur dritten Datei aus, der geänderten Kopie.
$signatures[2].StatusMessage


# =============================================================================
# Block 05  Dieselben drei Dateien starten: RemoteSigned und AllSigned
# =============================================================================
# Je Datei startet eine zweite PowerShell, erst mit der Ausführungsrichtlinie
# RemoteSigned, dann mit AllSigned. Die Richtlinie gilt nur für diesen einen
# Prozess.

# Geht die beiden Richtlinien nacheinander durch.
foreach ($policy in 'RemoteSigned', 'AllSigned') {
    # Gibt die Richtlinie als Überschrift aus.
    "--- $policy"
    # Startet je Richtlinie dieselben drei Dateien in fester Reihenfolge.
    foreach ($name in 'Ohne-Signatur.ps1', 'Get-Hello.ps1', 'Get-Hello-geaendert.ps1') {
        # Gibt den Namen der Datei aus, die gleich startet.
        $name
        # Startet die Datei mit -File in einer zweiten PowerShell; -ExecutionPolicy gilt nur
        # für diesen Prozess.
        Invoke-ChildShell -Arguments "-ExecutionPolicy $policy -File .\$name"
    }
}


# #############################################################################
# Abschnitt 3: Vertrauen herstellen
# #############################################################################

# =============================================================================
# Block 06  [ADMIN] Dem Aussteller vertrauen: Speicher Root des Rechners
# =============================================================================
# [ADMIN] Ändert den Vertrauensspeicher des Rechners. Nur am Trainerrechner.
# Export-Certificate schreibt den öffentlichen Teil des Zertifikats in eine
# Datei, Import-Certificate legt ihn in den Speicher Root des Rechners. Danach
# der Status der signierten und der geänderten Datei.

# Legt den Pfad der .cer-Datei im Arbeitsordner fest.
$certificateFile = Join-Path $workRoot 'kurs-signatur.cer'
# Schreibt den öffentlichen Teil des Zertifikats in die Datei, ohne privaten Schlüssel.
$exported = Export-Certificate -Cert $certificate -FilePath $certificateFile
# Gibt Namen und Größe der exportierten Datei aus.
"Exportiert:      $($exported.Name), $($exported.Length) Bytes"

# Ändert den Speicher des Rechners nur in einer Sitzung mit Adminrechten.
if ($isElevated) {
    # Legt das Zertifikat aus der Datei in Cert:\LocalMachine\Root, den Stammspeicher des
    # Rechners.
    $null = Import-Certificate -FilePath $certificateFile -CertStoreLocation Cert:\LocalMachine\Root
    # Prüft, ob der Fingerabdruck jetzt in Root steht.
    "In Root:         $(Test-Path -LiteralPath "Cert:\LocalMachine\Root\$($certificate.Thumbprint)")"
    # Liest den Status der signierten und der geänderten Datei noch einmal.
    Get-AuthenticodeSignature -FilePath $helloFile, $changedFile |
        ForEach-Object { '{0,-24} {1}' -f (Split-Path -Leaf $_.Path), $_.Status }
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 07  [ADMIN] AllSigned: Aussteller vertraut, Herausgeber noch nicht
# =============================================================================
# [ADMIN] Braucht Block 06. Nur am Trainerrechner.
# Das signierte Skript startet noch einmal unter AllSigned, in einer
# PowerShell, die nicht nachfragen kann.

# Startet nur mit Adminrechten, weil erst Block 06 den Aussteller in Root legt.
if ($isElevated) {
    # Startet das signierte Skript unter AllSigned in einer zweiten PowerShell, die
    # Invoke-ChildShell mit -NonInteractive aufruft.
    Invoke-ChildShell -Arguments '-ExecutionPolicy AllSigned -File .\Get-Hello.ps1'
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 08  [ADMIN] Dem Herausgeber vertrauen: Speicher TrustedPublisher
# =============================================================================
# [ADMIN] Ändert den Vertrauensspeicher des Rechners. Nur am Trainerrechner.
# Dasselbe Zertifikat kommt zusätzlich in den Speicher TrustedPublisher.
# Danach starten das signierte und das geänderte Skript unter AllSigned.

# Ändert den Speicher des Rechners nur in einer Sitzung mit Adminrechten.
if ($isElevated) {
    # Legt dasselbe Zertifikat zusätzlich in Cert:\LocalMachine\TrustedPublisher.
    $null = Import-Certificate -FilePath $certificateFile -CertStoreLocation Cert:\LocalMachine\TrustedPublisher
    # Prüft, ob der Fingerabdruck jetzt in TrustedPublisher steht.
    "In TrustedPublisher: $(Test-Path -LiteralPath "Cert:\LocalMachine\TrustedPublisher\$($certificate.Thumbprint)")"
    # Gibt den Namen der Datei aus, die gleich startet.
    'Get-Hello.ps1'
    # Startet das signierte Skript unter AllSigned in einer zweiten PowerShell.
    Invoke-ChildShell -Arguments '-ExecutionPolicy AllSigned -File .\Get-Hello.ps1'
    # Gibt den Namen der geänderten Kopie aus.
    'Get-Hello-geaendert.ps1'
    # Startet danach die geänderte Kopie unter AllSigned.
    Invoke-ChildShell -Arguments '-ExecutionPolicy AllSigned -File .\Get-Hello-geaendert.ps1'
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# #############################################################################
# Abschnitt 4: Schutzschichten
# #############################################################################

# =============================================================================
# Block 09  Execution Policy Restricted: eine Datei und zwei andere Wege
# =============================================================================
# Die Richtlinie Restricted für einen Prozess. Erst startet das unsignierte
# Skript als Datei. Dann kommt derselbe Inhalt über die Standardeingabe und
# danach als Text an Invoke-Expression.

# Gibt die Überschrift für den ersten Weg aus.
'--- als Datei'
# Startet das unsignierte Skript mit -File unter Restricted in einer zweiten PowerShell.
Invoke-ChildShell -Arguments '-ExecutionPolicy Restricted -File .\Ohne-Signatur.ps1'

# Gibt die Überschrift für den zweiten Weg aus.
'--- über die Standardeingabe'
# Wechselt in den Arbeitsordner, damit type die Datei findet.
Push-Location -LiteralPath $workRoot
# Lässt cmd den Inhalt der Datei mit type über eine Pipe an pwsh geben; -Command - liest
# die Befehle von der Standardeingabe.
& cmd /c 'type Ohne-Signatur.ps1 | pwsh -NoProfile -NonInteractive -ExecutionPolicy Restricted -Command - 2>&1' | ForEach-Object { "  $_" }
# Gibt den Exitcode der zweiten PowerShell aus.
"  (Exitcode $LASTEXITCODE)"
# Kehrt in den Ordner von vorher zurück.
Pop-Location

# Gibt die Überschrift für den dritten Weg aus.
'--- als Text an Invoke-Expression'
# Startet eine zweite PowerShell unter Restricted, die den Text der Datei mit Get-Content
# -Raw liest und an Invoke-Expression gibt.
Invoke-ChildShell -Arguments '-ExecutionPolicy Restricted -Command "Invoke-Expression (Get-Content .\Ohne-Signatur.ps1 -Raw)"'


# =============================================================================
# Block 10  AMSI: eine Zeichenkette, die erst zur Laufzeit entsteht
# =============================================================================
# Microsoft stellt eine Testzeichenkette bereit, die jeder Virenschutz als
# Schadcode meldet. Hier steht sie in drei Teilen und wird erst in der zweiten
# PowerShell zusammengesetzt und ausgeführt. Die Ausführungsrichtlinie ist
# Bypass. Der zweite Aufruf fängt den Fehler und gibt seine Kennung aus.

# Startet eine zweite PowerShell unter Bypass, die die drei Teile erst dort zusammensetzt
# und mit Invoke-Expression ausführt.
Invoke-ChildShell -Arguments ('-ExecutionPolicy Bypass -Command "Invoke-Expression (''AMSI Test Sample: '' + ''7e72c3ce-861b-4339-8740-'' + ''0ac1484c1386'')"')
''
# Führt dasselbe in try aus; catch gibt FullyQualifiedErrorId und den Typ der Ausnahme aus.
Invoke-ChildShell -Arguments ('-ExecutionPolicy Bypass -Command "try { Invoke-Expression (''AMSI Test Sample: '' + ''7e72c3ce-861b-4339-8740-'' + ''0ac1484c1386'') } catch { $_.FullyQualifiedErrorId; $_.Exception.GetType().Name }"')


# =============================================================================
# Block 11  Das Skriptblock-Protokoll lesen
# =============================================================================
# Zwei Skripte laufen in einer zweiten PowerShell, jedes mit einer Marke im
# Text. Im zweiten kommt zusätzlich das Wort Add-Type vor, nur als Text. Auf
# diesem Rechner ist keine Richtlinie für die Protokollierung eingeschaltet.
# Danach sucht der Block im Ereignisprotokoll von PowerShell nach den Marken.

# Erzeugt eine Marke aus Kursmarke- und acht Zeichen einer neuen GUID, eindeutig je Lauf.
$marker = "Kursmarke-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
# Schreibt das erste Skript, das nur die Marke mit dem Wort unauffaellig ausgibt.
Set-Content -LiteralPath (Join-Path $workRoot 'protokoll-a.ps1') -Value "'$marker unauffaellig'" -Encoding utf8
# Schreibt das zweite Skript mit der Marke und dem Wort Add-Type in der Zeichenkette.
Set-Content -LiteralPath (Join-Path $workRoot 'protokoll-b.ps1') -Value "'$marker auffaellig: Add-Type steht hier nur als Wort'" -Encoding utf8

# Merkt sich die Startzeit, damit die Suche nur Ereignisse ab jetzt liest.
$logStart = Get-Date
# Startet das erste Skript in einer zweiten PowerShell; $null = verwirft ihre Ausgabe.
$null = Invoke-ChildShell -Arguments '-ExecutionPolicy Bypass -File .\protokoll-a.ps1'
# Startet ebenso das zweite Skript.
$null = Invoke-ChildShell -Arguments '-ExecutionPolicy Bypass -File .\protokoll-b.ps1'
# Wartet, damit das Ereignisprotokoll mit dem Schreiben nachkommt.
Start-Sleep -Seconds 2

# Liest aus PowerShellCore/Operational die Ereignisse mit der Id 4104 ab der Startzeit;
# -ErrorAction SilentlyContinue unterdrückt die Meldung, wenn keines passt.
$logEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'PowerShellCore/Operational'; Id = 4104; StartTime = $logStart } -ErrorAction SilentlyContinue)
# Sucht nacheinander nach der Marke mit jedem der beiden Wörter.
foreach ($word in 'unauffaellig', 'auffaellig: Add-Type') {
    # Sammelt die Ereignisse, deren Text die Marke mit diesem Wort enthält.
    $found = @($logEvents | Where-Object { $_.Message -match "$marker $word" })
    # Gibt die Zahl der Treffer aus und, wenn es welche gibt, die Stufe des ersten Ereignisses.
    'Ereignisse 4104 zu "{0}": {1}{2}' -f $word, $found.Count, $(if ($found) { ", Stufe $($found[0].LevelDisplayName)" })
}


# =============================================================================
# Block 12  Sprachmodus ConstrainedLanguage
# =============================================================================
# Eine zweite PowerShell schaltet ihren Sprachmodus auf ConstrainedLanguage
# und versucht danach sechs Dinge: eine Methode an einem .NET-Typ, Add-Type,
# New-Object, [pscustomobject], ein Cmdlet und das Zurückschalten.

# Hält den Text des Skripts für die zweite PowerShell als Here-String in einfachen
# Anführungszeichen, ohne Ersetzung von Variablen.
$languageModeScript = @'
"vorher:  $($ExecutionContext.SessionState.LanguageMode)"
$ExecutionContext.SessionState.LanguageMode = 'ConstrainedLanguage'
"nachher: $($ExecutionContext.SessionState.LanguageMode)"
try { [System.IO.File]::Exists('C:\Windows\win.ini') } catch { "Methode an .NET-Typ: $($_.Exception.Message)" }
try { Add-Type -TypeDefinition 'public class K6 { }' } catch { "Add-Type: $($_.Exception.Message)" }
try { New-Object System.Net.WebClient } catch { "New-Object: $($_.Exception.Message)" }
try { [pscustomobject]@{ A = 1 } | Out-String } catch { "pscustomobject: $($_.Exception.Message)" }
"Cmdlets laufen: $((Get-ChildItem C:\Windows\win.ini).Name)"
try { $ExecutionContext.SessionState.LanguageMode = 'FullLanguage' } catch { "zurückschalten: $($_.Exception.Message)" }
'@
# Schreibt den Text als sprachmodus.ps1 in den Arbeitsordner.
Set-Content -LiteralPath (Join-Path $workRoot 'sprachmodus.ps1') -Value $languageModeScript -Encoding utf8
# Startet das Skript unter Bypass in einer zweiten PowerShell, die ihren Modus selbst
# umschaltet.
Invoke-ChildShell -Arguments '-ExecutionPolicy Bypass -File .\sprachmodus.ps1'


# =============================================================================
# Block 13  [ADMIN] Script Block Logging und Transcription per Richtlinie
# =============================================================================
# [ADMIN] Schaltet zwei Richtlinien in der Registry des Rechners ein und am
# Ende wieder aus. Nur am Trainerrechner.
# Mit der Richtlinie für Script Block Logging läuft das unauffällige Skript
# aus Block 11 noch einmal. Mit der Richtlinie für Transcription schreibt
# PowerShell danach eine Mitschrift in den Arbeitsordner.

# Ändert die Registry nur in einer Sitzung mit Adminrechten.
if ($isElevated) {
    # Legt den Schlüssel fest, unter dem PowerShell 7 seine Richtlinien liest.
    $policyRoot = 'HKLM:\Software\Policies\Microsoft\PowerShellCore'
    # Legt den Ordner für die Mitschriften im Arbeitsordner fest.
    $transcriptFolder = Join-Path $workRoot 'mitschriften'
    # Nimmt die Richtlinien im finally auch dann zurück, wenn ein Schritt scheitert.
    try {
        # Legt den Schlüssel ScriptBlockLogging unter den Richtlinien von PowerShell 7 an.
        $null = New-Item -Path "$policyRoot\ScriptBlockLogging" -Force
        # Schaltet Script Block Logging für alle neu gestarteten PowerShell-Prozesse ein.
        Set-ItemProperty -Path "$policyRoot\ScriptBlockLogging" -Name EnableScriptBlockLogging -Value '1'

        # Merkt sich die Startzeit für die Suche im Protokoll.
        $logStart = Get-Date
        # Startet das unauffällige Skript aus Block 11 noch einmal in einer zweiten PowerShell.
        $null = Invoke-ChildShell -Arguments '-ExecutionPolicy Bypass -File .\protokoll-a.ps1'
        # Wartet, damit das Ereignisprotokoll mit dem Schreiben nachkommt.
        Start-Sleep -Seconds 2
        # Sucht ab der Startzeit die Ereignisse 4104, deren Text die Marke mit unauffaellig
        # enthält.
        $found = @(Get-WinEvent -FilterHashtable @{ LogName = 'PowerShellCore/Operational'; Id = 4104; StartTime = $logStart } -ErrorAction SilentlyContinue |
                Where-Object { $_.Message -match "$marker unauffaellig" })
        # Gibt die Zahl der Treffer aus und, wenn es welche gibt, die Stufe des ersten.
        'Ereignisse 4104 zu "unauffaellig" mit Richtlinie: {0}{1}' -f $found.Count, $(if ($found) { ", Stufe $($found[0].LevelDisplayName)" })

        # Legt den Schlüssel Transcription unter den Richtlinien an.
        $null = New-Item -Path "$policyRoot\Transcription" -Force
        # Schaltet die Mitschrift für alle neu gestarteten PowerShell-Prozesse ein.
        Set-ItemProperty -Path "$policyRoot\Transcription" -Name EnableTranscripting -Value 1
        # Lenkt die Mitschriften in den Ordner mitschriften im Arbeitsordner.
        Set-ItemProperty -Path "$policyRoot\Transcription" -Name OutputDirectory -Value $transcriptFolder
        # Schreibt in die Mitschrift zu jedem Befehl einen Kopf mit seiner Startzeit.
        Set-ItemProperty -Path "$policyRoot\Transcription" -Name EnableInvocationHeader -Value 1

        # Startet das unauffällige Skript noch einmal, diesmal mit beiden Richtlinien.
        $null = Invoke-ChildShell -Arguments '-ExecutionPolicy Bypass -File .\protokoll-a.ps1'
        # Sucht alle Dateien im Ordner der Mitschriften, auch in Unterordnern.
        $transcripts = @(Get-ChildItem -LiteralPath $transcriptFolder -Recurse -File -ErrorAction SilentlyContinue)
        # Gibt die Zahl der Mitschriften aus.
        "Mitschriften im Arbeitsordner: $($transcripts.Count)"
        # Zeigt die letzten acht Zeilen der zuletzt gefundenen Mitschrift.
        $transcripts | Select-Object -Last 1 | ForEach-Object { Get-Content -LiteralPath $_.FullName | Select-Object -Last 8 }
    }
    finally {
        # Beide Richtlinien wieder aus. Leere Schlüssel verschwinden mit.
        Remove-Item -Path "$policyRoot\ScriptBlockLogging", "$policyRoot\Transcription" -Recurse -Force -ErrorAction SilentlyContinue
        # Löscht auch den Schlüssel PowerShellCore, wenn er danach weder Unterschlüssel
        # noch Werte hat.
        if ((Test-Path -Path $policyRoot) -and -not (Get-ChildItem -Path $policyRoot) -and -not (Get-Item -Path $policyRoot).Property) {
            # Entfernt den leeren Schlüssel PowerShellCore.
            Remove-Item -Path $policyRoot -Force
        }
        # Prüft, ob der Schlüssel der Richtlinien noch existiert.
        "Richtlinienschlüssel noch vorhanden: $(Test-Path -Path $policyRoot)"
    }
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 14  Aufräumen nach Hälfte A
# =============================================================================
# Entfernt das Zertifikat der Vorführung samt privatem Schlüssel aus dem
# Speicher des Benutzers und, [ADMIN] in einer Sitzung mit Adminrechten, aus
# den beiden Speichern des Rechners. Ohne -DeleteKey bliebe der Schlüssel als
# Datei im Profil liegen. Der Arbeitsordner bleibt stehen, Block 00 legt ihn
# vor Hälfte B neu an.

# Sammelt die Speicher, in denen der Block nach dem Zertifikat sucht, zuerst den des Benutzers.
$stores = @('Cert:\CurrentUser\My')
# Nimmt die beiden Speicher des Rechners nur mit Adminrechten dazu.
if ($isElevated) {
    # Hängt Root und TrustedPublisher des Rechners an die Liste an.
    $stores += 'Cert:\LocalMachine\Root', 'Cert:\LocalMachine\TrustedPublisher'
}
# Geht die Speicher einzeln durch.
foreach ($store in $stores) {
    # Sucht im Speicher die Zertifikate mit dem Betreff der Vorführung und entfernt jedes.
    Get-ChildItem -Path $store | Where-Object { $_.Subject -eq $demoSubject } | ForEach-Object {
        # Unterscheidet den Speicher des Benutzers, in dem auch der private Schlüssel liegt.
        if ($store -eq 'Cert:\CurrentUser\My') {
            # Löscht das Zertifikat und mit -DeleteKey die Datei des privaten Schlüssels.
            Remove-Item -Path "$store\$($_.Thumbprint)" -DeleteKey
        }
        else {
            # Löscht in den Speichern des Rechners nur das Zertifikat, dort liegt kein
            # privater Schlüssel.
            Remove-Item -Path "$store\$($_.Thumbprint)"
        }
    }
    # Prüft je Speicher, ob noch ein Zertifikat mit dem Betreff der Vorführung darin liegt.
    '{0,-38} noch vorhanden: {1}' -f $store, [bool](Get-ChildItem -Path $store | Where-Object { $_.Subject -eq $demoSubject })
}
# Weist ohne Adminrechte darauf hin, dass die Speicher des Rechners ungeprüft bleiben.
if (-not $isElevated) {
    # Gibt den Hinweis zu den Speichern des Rechners aus.
    'Die Speicher des Rechners prüft und leert dieser Block nur mit Adminrechten.'
}


# #############################################################################
# Hälfte B
# Abschnitt 5: WinRM am Trainerrechner
# #############################################################################

# =============================================================================
# Block 15  [ADMIN] WinRM und PowerShell-Remoting einschalten
# =============================================================================
# [ADMIN] Startet den Dienst WinRM, legt einen Listener an und öffnet die
# Firewall. Nur am Trainerrechner. Block 26 stellt den Stand von vorher
# wieder her: Er steht dafür in der Datei winrm-vorher.json neben dem Ordner
# arbeit, dazu die Endpunkte und Listener, die es vorher schon gab (die Namen
# der Schlüssel unter HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WSMAN,
# lesbar auch bei gestopptem Dienst).
# Enable-PSRemoting läuft einmal in PowerShell 7 und einmal in Windows
# PowerShell 5.1. Danach zeigen die Zeilen den Dienst, die Endpunkte und den
# Listener.

# Legt die Datei für den Stand von WinRM vor Block 15 neben dem Ordner arbeit fest.
$winrmStateFile = Join-Path $demoRoot 'winrm-vorher.json'
# Legt den Schlüssel fest, unter dem LocalAccountTokenFilterPolicy steht.
$tokenKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
# Legt den Schlüssel fest, unter dem WinRM Endpunkte und Listener in der Registry führt.
$wsmanKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WSMAN'

# Ändert WinRM nur in einer Sitzung mit Adminrechten.
if ($isElevated) {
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
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 16  [ADMIN] Zwei Endpunkte: welche PowerShell antwortet
# =============================================================================
# [ADMIN] Braucht Block 15. Nur am Trainerrechner.
# Zwei Sitzungen von PowerShell 7 aus zum eigenen Rechner: die erste ohne
# Angabe eines Endpunkts, die zweite mit -ConfigurationName PowerShell.7. Jede
# meldet, welche PowerShell in ihr läuft.

# Öffnet die Sitzungen nur in einer Sitzung mit Adminrechten, in der Block 15 lief.
if ($isElevated) {
    # Legt einen Skriptblock an, der Version, Edition und Prozessnamen der PowerShell meldet,
    # in der er läuft.
    $describeShell = { "PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition)), Prozess $((Get-Process -Id $PID).ProcessName)" }

    # Öffnet über WinRM eine Sitzung zum eigenen Rechner, ohne -ConfigurationName.
    $defaultSession = New-PSSession -ComputerName localhost
    # Gibt Endpunkt und Transport der ersten Sitzung aus.
    "Sitzung 1: Endpunkt $($defaultSession.ConfigurationName), Transport $($defaultSession.Transport)"
    # Führt den Skriptblock in der ersten Sitzung aus und gibt seine Meldung eingerückt aus.
    "  $(Invoke-Command -Session $defaultSession -ScriptBlock $describeShell)"

    # Öffnet eine zweite Sitzung zum eigenen Rechner, mit dem Endpunkt PowerShell.7.
    $coreSession = New-PSSession -ComputerName localhost -ConfigurationName PowerShell.7
    # Gibt Endpunkt und Transport der zweiten Sitzung aus.
    "Sitzung 2: Endpunkt $($coreSession.ConfigurationName), Transport $($coreSession.Transport)"
    # Führt denselben Skriptblock in der zweiten Sitzung aus.
    "  $(Invoke-Command -Session $coreSession -ScriptBlock $describeShell)"
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 17  [ADMIN] Getrennte Sitzung
# =============================================================================
# [ADMIN] Braucht Block 15. Nur am Trainerrechner.
# Eine Sitzung bekommt einen Namen und eine Variable. Disconnect-PSSession
# trennt sie. Eine zweite PowerShell, ein eigener Prozess, sucht die Sitzung,
# verbindet sich mit ihr und liest die Variable.

# Arbeitet nur in einer Sitzung mit Adminrechten, in der Block 15 lief.
if ($isElevated) {
    # Öffnet eine Sitzung mit dem Namen Kursdienst zum Endpunkt PowerShell.7.
    $workSession = New-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 -Name Kursdienst
    # Setzt in der Sitzung die Variable $answer.
    Invoke-Command -Session $workSession -ScriptBlock { $answer = 42 }
    # Trennt die Sitzung und gibt Name, Zustand und Verfügbarkeit des Objekts aus, das
    # Disconnect-PSSession zurückgibt.
    Disconnect-PSSession -Session $workSession | ForEach-Object { "Nach dem Trennen: $($_.Name), Zustand $($_.State), Verfügbarkeit $($_.Availability)" }

    # Gibt die Überschrift für die Ausgabe des zweiten Prozesses aus.
    'Zweiter Prozess:'
    # Startet eine zweite PowerShell: Sie listet mit Get-PSSession die Sitzungen am Endpunkt,
    # verbindet sich mit Connect-PSSession mit Kursdienst, liest $answer und entfernt die
    # Sitzung.
    Invoke-ChildShell -Arguments '-Command "Get-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 | ForEach-Object { ''gefunden: '' + $_.Name + '', Zustand '' + $_.State }; $r = Connect-PSSession -ComputerName localhost -ConfigurationName PowerShell.7 -Name Kursdienst; ''Wert aus der Sitzung: '' + (Invoke-Command -Session $r -ScriptBlock { $answer }); Remove-PSSession $r"'
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 18  [ADMIN] CIM aus der Ferne
# =============================================================================
# [ADMIN] Braucht Block 15. Nur am Trainerrechner.
# New-CimSession öffnet eine CIM-Sitzung zum eigenen Rechner. Die Zeilen
# zeigen das Protokoll der Sitzung, den Typ des Ergebnisses und daneben die
# Zahl der PSSessions.

# Arbeitet nur in einer Sitzung mit Adminrechten, in der Block 15 lief.
if ($isElevated) {
    # Öffnet eine CIM-Sitzung zum eigenen Rechner über -ComputerName localhost.
    $cimSession = New-CimSession -ComputerName localhost
    # Gibt Rechner und Protokoll der CIM-Sitzung aus.
    "CIM-Sitzung:    Rechner $($cimSession.ComputerName), Protokoll $($cimSession.Protocol)"

    # Fragt über die CIM-Sitzung die Klasse Win32_OperatingSystem ab.
    $operatingSystem = Get-CimInstance -CimSession $cimSession -ClassName Win32_OperatingSystem
    # Gibt den ersten Typnamen des Ergebnisses aus.
    "Typ:            $($operatingSystem.PSTypeNames[0])"
    # Gibt den Rechner aus, den CIM an das Ergebnis hängt.
    "PSComputerName: $($operatingSystem.PSComputerName)"
    # Gibt den .NET-Typ von LastBootUpTime aus.
    "LastBootUpTime: $($operatingSystem.LastBootUpTime.GetType().Name)"
    # Fragt den Dienst WinRM über die Klasse Win32_Service ab, mit -Filter schon auf dem
    # Rechner gefiltert, und gibt Name, Zustand und Startart aus.
    Get-CimInstance -CimSession $cimSession -ClassName Win32_Service -Filter "Name='WinRM'" |
        ForEach-Object { "Dienst:         $($_.Name), $($_.State), Start $($_.StartMode)" }

    # Zählt die offenen CIM-Sitzungen und daneben die PSSessions dieser Konsole.
    "CIM-Sitzungen:  $(@(Get-CimSession).Count), PSSessions daneben: $(@(Get-PSSession).Count)"
    # Schließt alle CIM-Sitzungen dieser Konsole.
    Get-CimSession | Remove-CimSession
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 19  [ADMIN] Zweiter Sprung: aus der Sitzung weiter
# =============================================================================
# [ADMIN] Braucht Block 16. Nur am Trainerrechner.
# In der Sitzung aus Block 16 meldet whoami, wer dort arbeitet. Dann versucht
# derselbe Benutzer von dort aus zwei Dinge, die er am Rechner selbst darf:
# einen weiteren Remoting-Aufruf und den Zugriff auf eine Freigabe.

# Arbeitet nur in einer Sitzung mit Adminrechten, mit $coreSession aus Block 16.
if ($isElevated) {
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
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# #############################################################################
# Abschnitt 6: SSH zum Kursserver
# #############################################################################

# =============================================================================
# Block 20  Eine Sitzung über SSH
# =============================================================================
# New-PSSession -HostName baut die Sitzung über ssh auf. Den Namen
# imp-nord-01 löst der Eintrag in ~\.ssh\config auf. Die Zeilen zeigen die
# Sitzung und was ein Befehl in ihr über seine Umgebung meldet.

# Öffnet mit -HostName eine Sitzung über SSH zum ersten Importserver, imp-nord-01.
$nord = New-PSSession -HostName $courseServers[0]
# Gibt Rechner, Zustand, Endpunkt und Transport der Sitzung aus.
"Sitzung:        $($nord.ComputerName), Zustand $($nord.State), Endpunkt $($nord.ConfigurationName), Transport $($nord.Transport)"

# Lässt den Server ein Objekt mit Rechner, Benutzer, PowerShell, System und Ordner bauen
# und holt es zurück.
$environmentInfo = Invoke-Command -Session $nord -ScriptBlock {
    [pscustomobject]@{
        Rechner    = [Environment]::MachineName
        Benutzer   = [Environment]::UserName
        PowerShell = "$($PSVersionTable.PSVersion)"
        System     = $PSVersionTable.OS
        Ordner     = (Get-Location).Path
    }
}
# Gibt den Rechnernamen aus, den der Server selbst meldet.
"Rechner:        $($environmentInfo.Rechner)"
# Gibt das Konto aus, unter dem der Befehl auf dem Server lief.
"Benutzer:       $($environmentInfo.Benutzer)"
# Gibt die Version der PowerShell auf dem Server aus.
"PowerShell:     $($environmentInfo.PowerShell)"
# Gibt das Betriebssystem des Servers aus.
"System:         $($environmentInfo.System)"
# Gibt das Verzeichnis aus, in dem die Sitzung auf dem Server steht.
"Ordner:         $($environmentInfo.Ordner)"
# Gibt den ersten Typnamen des zurückgekommenen Objekts aus.
"Typ:            $($environmentInfo.PSTypeNames[0])"
# Listet die Eigenschaften, deren Name mit PS oder Runspace beginnt, durch Komma getrennt.
"Dazugekommen:   $(($environmentInfo.PSObject.Properties | Where-Object { $_.Name -match '^(PS|Runspace)' } | ForEach-Object { $_.Name }) -join ', ')"


# =============================================================================
# Block 21  Zwei Aufrufe: in der Sitzung und einzeln
# =============================================================================
# Der erste Aufruf setzt auf dem Server eine Variable auf 41, der zweite gibt
# sie plus 1 aus. Einmal laufen beide Aufrufe in der Sitzung aus Block 20,
# einmal als zwei Einzelaufrufe mit -HostName.

# Setzt in der Sitzung aus Block 20 die Variable $counter auf 41.
Invoke-Command -Session $nord -ScriptBlock { $counter = 41 }
# Gibt $counter plus 1 aus einem zweiten Aufruf in derselben Sitzung aus.
"Zwei Aufrufe in der Sitzung: $(Invoke-Command -Session $nord -ScriptBlock { $counter + 1 })"

# Setzt $counter auf 41, diesmal in einem Einzelaufruf mit -HostName statt -Session.
Invoke-Command -HostName $courseServers[0] -ScriptBlock { $counter = 41 }
# Gibt $counter plus 1 aus einem zweiten Einzelaufruf mit -HostName aus.
"Zwei Einzelaufrufe:          $(Invoke-Command -HostName $courseServers[0] -ScriptBlock { $counter + 1 })"


# =============================================================================
# Block 22  Vier Sitzungen, ein Aufruf
# =============================================================================
# Drei weitere Sitzungen kommen dazu. Ein Aufruf von Invoke-Command geht an
# alle vier: Jeder Server zählt seine Messwertdateien und nennt die neueste.
# Die Zeilen zeigen die Reihenfolge der Sitzungen, die Reihenfolge der
# Antworten und die Antworten selbst.

# Öffnet zu den drei übrigen Servern je eine Sitzung und stellt sie hinter die Sitzung aus
# Block 20.
$sessions = @($nord) + @($courseServers | Select-Object -Skip 1 | ForEach-Object { New-PSSession -HostName $_ })

# Schickt einen Aufruf an alle vier Sitzungen: Jeder Server zählt seine Messwertdateien,
# summiert ihre Bytes und nennt die neueste.
$inventory = Invoke-Command -Session $sessions -ScriptBlock {
    $files = Get-ChildItem -Path /srv/import/messwerte/*.csv
    [pscustomobject]@{
        Rechner = [Environment]::MachineName
        Dateien = $files.Count
        Bytes   = [long]($files | Measure-Object -Property Length -Sum).Sum
        Neueste = ($files | Sort-Object Name | Select-Object -Last 1).Name
    }
}

# Gibt die Server in der Reihenfolge der Sitzungen in $sessions aus.
"Sitzungen:        $(($sessions | ForEach-Object { $_.ComputerName }) -join ', ')"
# Gibt die Server in der Reihenfolge aus, in der ihre Antworten in $inventory stehen.
"Antworten kamen:  $(($inventory | ForEach-Object { $_.Rechner }) -join ', ')"
# Sortiert die Antworten nach Rechner und zeigt sie mit PSComputerName als Tabelle.
$inventory | Sort-Object Rechner | Format-Table Rechner, Dateien, Bytes, Neueste, PSComputerName -AutoSize


# =============================================================================
# Block 23  Zweiter Sprung über SSH: von Nord weiter nach Süd
# =============================================================================
# In der Sitzung auf imp-nord-01 prüft der Block, ob der Nachbar imp-sued-01
# von dort erreichbar ist. Dann versucht dasselbe Konto von dort aus zwei
# Wege zum Nachbarn: ssh und Invoke-Command. BatchMode verbietet ssh jede
# Rückfrage. Den Hostschlüssel des Nachbarn nimmt ssh beim ersten Kontakt an
# (StrictHostKeyChecking=accept-new) und schreibt ihn in eine eigene Datei
# unter /tmp, nicht in ~/.ssh/known_hosts des Kontos. Daher kommt die Zeile
# "Warning: Permanently added ..." in der Ausgabe. Am Ende löscht der Block
# die Datei, das Konto auf imp-nord-01 bleibt, wie es ist.

# Schickt den Skriptblock in die Sitzung auf imp-nord-01: Er prüft dort den Port 22 des
# Nachbarn, versucht ssh und Invoke-Command zu imp-sued-01 und löscht am Ende die Datei
# mit dem Hostschlüssel.
Invoke-Command -Session $nord -ScriptBlock {
    $account = [Environment]::UserName
    $knownHosts = "/tmp/kurs-known-hosts-$account"
    "Ich bin $([Environment]::MachineName) als $account"
    "Nachbar imp-sued-01 erreichbar: $(Test-Connection -TargetName imp-sued-01 -TcpPort 22 -Quiet)"

    $output = ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$knownHosts" "$account@imp-sued-01" hostname 2>&1
    "ssh weiter nach imp-sued-01: $(@($output | ForEach-Object { "$_" }) -join ' | ') (Exitcode $LASTEXITCODE)"

    try {
        $sshOptions = @{ BatchMode = 'yes'; StrictHostKeyChecking = 'accept-new'; UserKnownHostsFile = $knownHosts }
        Invoke-Command -HostName imp-sued-01 -UserName $account -Options $sshOptions -ScriptBlock { [Environment]::MachineName } -ErrorAction Stop
    }
    catch {
        "Invoke-Command weiter nach imp-sued-01: $($_.Exception.Message)"
    }
    finally {
        Remove-Item -LiteralPath $knownHosts -Force -ErrorAction SilentlyContinue
        "Datei $knownHosts noch vorhanden: $(Test-Path -LiteralPath $knownHosts)"
    }
}


# #############################################################################
# Abschnitt 7: JEA: ein eingeschränkter Endpunkt
# #############################################################################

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

# Legt den Ordner des Moduls KursJea unter Program Files\PowerShell\Modules fest.
$jeaModule = Join-Path $env:ProgramFiles 'PowerShell\Modules\KursJea'
# Legt den Pfad der Sitzungskonfiguration KursImport.pssc im Arbeitsordner fest.
$jeaConfigurationFile = Join-Path $workRoot 'KursImport.pssc'

# Legt Rolle und Endpunkt nur in einer Sitzung mit Adminrechten an.
if ($isElevated) {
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
        VisibleCmdlets          = 'Get-Service', @{ Name = 'Get-Content'; Parameters = @{ Name = 'Path'; ValidatePattern = "^$([regex]::Escape($workRoot))\\[\w.-]+\.txt$" } }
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
        TranscriptDirectory = Join-Path $workRoot 'jea-mitschriften'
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
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 25  [ADMIN] In der eingeschränkten Sitzung
# =============================================================================
# [ADMIN] Braucht Block 24. Nur am Trainerrechner.
# Eine Sitzung zum Endpunkt KursImport. Die Zeilen zeigen, welche Befehle es
# dort gibt und wer dort arbeitet. Danach vier Versuche: eine Datei im
# erlaubten Ordner, eine Datei außerhalb, ein Befehl, den die Rolle nicht
# nennt, und eine Variable im Skriptblock.

# Arbeitet nur in einer Sitzung mit Adminrechten, in der Block 24 lief.
if ($isElevated) {
    # Legt die Probedatei jea-probe.txt im Arbeitsordner an.
    Set-Content -LiteralPath (Join-Path $workRoot 'jea-probe.txt') -Value 'Zeile aus der Datei'
    # Öffnet eine Sitzung zum Endpunkt KursImport am eigenen Rechner.
    $jeaSession = New-PSSession -ComputerName localhost -ConfigurationName KursImport

    # Holt die Namen aller Befehle, die die Sitzung kennt, sortiert und durch Komma getrennt.
    "Befehle in der Sitzung: $((Invoke-Command -Session $jeaSession -ScriptBlock { Get-Command } | Sort-Object Name | ForEach-Object { $_.Name }) -join ', ')"
    # Gibt aus, unter welchem Konto whoami.exe in der Sitzung läuft.
    "whoami:                 $(Invoke-Command -Session $jeaSession -ScriptBlock { whoami.exe })"
    # Fragt in der Sitzung den Dienst WinRM ab und gibt seinen Zustand aus.
    "Dienst WinRM:           $((Invoke-Command -Session $jeaSession -ScriptBlock { Get-Service -Name WinRM }).Status)"

    # Legt den Pfad der Probedatei für den ersten Versuch fest.
    $allowedFile = Join-Path $workRoot 'jea-probe.txt'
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
    "Mitschriften der Sitzung: $(@(Get-ChildItem -LiteralPath (Join-Path $workRoot 'jea-mitschriften') -Recurse -File).Count)"
}
else {
    # Meldet ohne Adminrechte, dass der Block nichts geändert hat.
    $adminNotice
}


# =============================================================================
# Block 26  Aufräumen nach Hälfte B
# =============================================================================
# Schließt alle Sitzungen. [ADMIN] In einer Sitzung mit Adminrechten entfernt
# der Block außerdem den Endpunkt KursImport und das Modul KursJea und stellt
# WinRM, Listener, Firewallregeln und die Einstellung für lokale Konten auf
# den Stand aus winrm-vorher.json zurück. Endpunkte und Listener entfernt er
# nur, wenn es sie vor Block 15 nicht gab. War Remoting vorher schon
# eingeschaltet (WinRM lief, mit mindestens einem Listener), bleibt es
# eingeschaltet: kein Disable-PSRemoting. Zuletzt verschwindet der
# Arbeitsordner.

# Schließt alle Sitzungen dieser Konsole, über WinRM und über SSH.
Get-PSSession | Remove-PSSession
# Zählt die Sitzungen, die Get-PSSession danach noch kennt.
"Sitzungen:               $(@(Get-PSSession).Count)"

# Dieselben Pfade wie in Block 15 und Block 24: So läuft der Block auch in
# einer neuen Konsole, in der nur Block 00 gelaufen ist.
$winrmStateFile = Join-Path $demoRoot 'winrm-vorher.json'
# Legt wie in Block 15 den Schlüssel mit LocalAccountTokenFilterPolicy fest.
$tokenKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'

# Nimmt WinRM und JEA nur mit Adminrechten und nur mit dem Stand aus Block 15 zurück.
if ($isElevated -and (Test-Path -LiteralPath $winrmStateFile)) {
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
elseif ($isElevated) {
    # Meldet mit Adminrechten, dass ohne winrm-vorher.json nichts zurückzunehmen ist.
    'WinRM und JEA: keine Datei winrm-vorher.json (Block 15 nicht gelaufen oder schon aufgeräumt). Nichts zurückgenommen.'
}
elseif ($IsWindows) {
    # Meldet unter Windows ohne Adminrechte, dass der Block WinRM und JEA nicht anfasst.
    'WinRM und JEA: nichts zurückzunehmen, die Sitzung hat keine Adminrechte.'
}

# Löscht den Arbeitsordner, wenn es ihn noch gibt.
if (Test-Path -LiteralPath $workRoot) {
    # Entfernt den Ordner arbeit mit allem, was die Blöcke darin angelegt haben.
    Remove-Item -LiteralPath $workRoot -Recurse -Force
}
# Zeigt, ob der Arbeitsordner noch existiert.
"Arbeitsordner vorhanden: $(Test-Path -LiteralPath $workRoot)"
