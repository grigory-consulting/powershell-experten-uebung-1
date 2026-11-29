# Übung 6: Signieren, Secrets, Fernabfrage

Das Modul `MeasurementTools` liest Messwertdateien ein, prüft die Werte und fasst sie je Gerät zusammen. Jetzt soll es auf den Windows-Server, der nachts die Auswertung für die Importserver der vier Standorte startet. Dort gilt die Ausführungsrichtlinie `AllSigned`. Dafür fehlen noch drei Dinge. Erstens bekommt das Modul vor der Auslieferung eine Signatur, und vor dem Einsatz prüft jemand, ob jede Datei noch so ist, wie sie signiert wurde. Zweitens meldet sich das nächtliche Skript mit einem Dienstkonto an der Freigabe des Datenbankservers `db-nord-01` an und braucht dafür Anmeldedaten, ohne dass das Passwort im Skript steht. Drittens soll morgens niemand mehr an jedem Server einzeln nachsehen müssen, ob der Importdienst bereit ist: Die vier Importserver laufen unter Linux, der Stand kommt über SSH. Für alle drei Aufgaben hat das Modul seit Kurzem Befehle in einer ersten Fassung. In dieser Übung bauen Sie diese Befehle aus.

Die Übung hat zwei Teile. Teil A (Sicherheit) folgt auf die Folien zu den Anmeldeinformationen, Teil B (Fernabfrage) auf die Folien zum Remoting.

## Ziel

| Befehl | Teil | Liefert |
|---|---|---|
| `Test-ModuleSignature` | A | je Skriptdatei eines Modulordners ein Objekt mit `File`, `Status`, `Signer`, `ExpectedSigner` |
| `Save-ServiceCredential`, `Get-ServiceCredential` | A | speichern Anmeldedaten unter einem Namen als Datei und lesen sie wieder; lässt sich nichts lesen, ein Fehler mit verständlicher Meldung |
| `Get-ImportServerState` | B | je Sitzung ein Objekt mit `Server`, `Site`, `Version`, `Status`, `QueueLength` |
| `Get-ImportErrorSummary` | B | je Sitzung genau ein Objekt mit `Server`, `ErrorCount`, `Codes`, `Problem`, auch wenn ein Server ausfällt |

Am Ende laufen diese Zeilen und liefern Objekte, mit denen die Pipeline weiterarbeiten kann:

```powershell
Test-ModuleSignature -Path .\arbeit\auslieferung\MeasurementTools | Format-Table
Get-ImportServerState -Session $sessions | Format-Table
Get-ImportErrorSummary -Session $sessions | Format-Table
```

## Voraussetzungen

- Windows mit PowerShell 7.6, VS Code mit der PowerShell-Erweiterung, Pester 5.
- Der SSH-Client von Windows: `Get-Command ssh` zeigt `ssh.exe`. Endet der Befehl mit einem Fehler, fehlt auf dem Rechner der OpenSSH-Client, eine optionale Funktion von Windows, und Teil B geht an diesem Rechner nicht. Sagen Sie es dem Trainer vor Teil B.
- Keine Adminrechte. Die Zusatzaufgabe A ändert die Vertrauensspeicher Ihres Benutzers; sie ist freiwillig, und unten steht, wie Sie die Änderung zurücknehmen.
- Teil A: Internet nur für die Installation von zwei Modulen in Aufgabe A2.
- Teil B: eine Verbindung zu den Kursservern und Ihr Kurskonto mit Passwort. Beides bekommen Sie im Kurs.
- Alle Befehle unten laufen im Ordner dieser Übung, also dort, wo diese Datei liegt.

## Was im Ordner liegt

| Pfad | Inhalt |
|---|---|
| `start\MeasurementTools\` | das Modul mit den drei bekannten Befehlen und den fünf neuen in erster Fassung. Hier arbeiten Sie. |
| `start\MeasurementTools\Public\Test-ModuleSignature.ps1` | Aufgabe A1 |
| `start\MeasurementTools\Public\Save-ServiceCredential.ps1`, `Get-ServiceCredential.ps1` | Aufgabe A2 |
| `start\MeasurementTools\Public\Get-ImportServerState.ps1` | Aufgabe B1 |
| `start\MeasurementTools\Public\Get-ImportErrorSummary.ps1` | Aufgabe B2 und B3 |
| `vorgabe\zugang-trainer.xml` | Anmeldedaten des Dienstkontos, die der Trainer für die Übung mit `Export-Clixml` abgelegt hat (Aufgabe A2) |
| `vorgabe\ssh-config-kursserver.txt` | die Einträge der vier Importserver für Ihre Datei `~\.ssh\config` (Teil B) |
| `tests\` | Selbstkontrolle, eine Datei je Teil |
| `vorfuehrung\Vorfuehrung.ps1` | Skript der Vorführung zum Nachlesen |
| `EXPECTED_RESULTS.md` | erwartete Ausgaben zum Vergleichen |

Die Musterlösung folgt nach der Übung.

Das Modul im Startstand hat die Version 0.1.0 und baut auf dem Stand nach Übung 1 auf. Die Erweiterungen aus den Übungen 3 bis 5 braucht diese Übung nicht, sie sind deshalb nicht dabei.

## Vorbereitung

**1. Die Ausgangslage ansehen**

```powershell
Import-Module .\start\MeasurementTools -Force
Get-Command -Module MeasurementTools
```

Sie sehen acht Befehle. Lesen Sie die fünf neuen Dateien unter `start\MeasurementTools\Public`: Die Hilfe jeder Datei sagt, was die erste Fassung kann und was ihr fehlt.

Laden Sie das Modul nach jeder Änderung mit `-Force` neu. Die Selbstkontrolle macht das bei jedem Lauf von selbst.

**2. Die Selbstkontrolle starten**

```powershell
Invoke-Pester .\tests\TeilA-Sicherheit.Tests.ps1 -Output Detailed   # Teil A
```

Die Überschriften `Describing Aufgabe A1 …` und `Describing Aufgabe A2 …` gehören zu den Aufgaben unten. Die Tests zu Aufgabe A1 sind übersprungen, bis Sie Schritt 1 dieser Aufgabe erledigt haben, einer von ihnen bis Schritt 4; Pester nennt den Grund. Vor der ersten Aufgabe lautet die letzte Zeile `Tests Passed: 7, Failed: 3, Skipped: 14`. Einige Tests sind schon grün: Sie halten fest, was die erste Fassung richtig macht und was dabei so bleiben soll. Die Zählung nach jeder Aufgabe steht in `EXPECTED_RESULTS.md`.

Die Tests zu Teil B brauchen Ihre Sitzungen zu den Importservern. Wie Sie sie aufbauen und an die Tests übergeben, steht am Anfang von Teil B.

Die Tests arbeiten in einem eigenen Ordner, den Pester anlegt und am Ende entfernt. Ihre Ablage für Anmeldedaten, Ihr signiertes Modul, die Zertifikatspeicher und die Importserver fassen sie nicht an.

## Teil A: Sicherheit

Signieren und Prüfen läuft nur unter Windows.

### Aufgabe A1: Modul signieren und prüfen

Das Modul geht als Kopie auf den Windows-Server, der nachts die Auswertung startet. Unter `AllSigned` lädt es dort nur mit Signatur. Vor der Auslieferung signieren Sie jede Skriptdatei, und `Test-ModuleSignature` soll danach zeigen, ob eine Datei seit dem Signieren geändert wurde.

**Schritt 1: Ein Zertifikat zum Signieren anlegen.** Das Zertifikat kommt in Ihren eigenen Speicher, Adminrechte braucht das nicht. Die Tests suchen es unter genau diesem Betreff.

```powershell
New-SelfSignedCertificate -Type CodeSigningCert -Subject "CN=Kurs Signatur $env:USERNAME" -CertStoreLocation Cert:\CurrentUser\My
```

**Schritt 2: Eine Kopie des Moduls signieren.**

```powershell
$null = New-Item -Path .\arbeit\auslieferung -ItemType Directory -Force
Copy-Item -Path .\start\MeasurementTools -Destination .\arbeit\auslieferung -Recurse -Force
```

Signieren Sie in der Kopie unter `arbeit\auslieferung\MeasurementTools` alle Skriptdateien mit dem Zertifikat aus Schritt 1. Dass `Set-AuthenticodeSignature` dabei `UnknownError` meldet, ist hier kein Fehler: Ihr Rechner vertraut dem Zertifikat nicht, die Signatur steht trotzdem in der Datei.

**Erst ansehen.** Was meldet die erste Fassung für die Kopie, und wie viele Skriptdateien hat die Kopie?

```powershell
Test-ModuleSignature -Path .\arbeit\auslieferung\MeasurementTools
Get-ChildItem -Path .\arbeit\auslieferung\MeasurementTools -Recurse -File
```

**Ziel.** `Test-ModuleSignature` meldet je Skriptdatei des Modulordners ein Objekt, auch für die Dateien in den Unterordnern. Skriptdateien sind alle Dateien mit den Endungen `.ps1`, `.psm1`, `.psd1` und `.ps1xml`; andere Dateien lässt der Befehl aus. Jedes Objekt hat drei Eigenschaften: `File` ist der Pfad der Datei unterhalb des Modulordners (zum Beispiel `Private\ConvertTo-MeasurementValue.ps1`), `Status` ist der Status der Signatur als Text, `Signer` ist der Betreff des Zertifikats, mit dem die Datei signiert ist, und bei einer Datei ohne Signatur leer. Gibt es den Ordner nicht, endet der Aufruf mit einem Fehler.

**Schritt 3: Eine Datei ändern.** Ändern Sie in der Kopie eine der signierten Dateien: Ein Leerzeichen mehr genügt. Lassen Sie `Test-ModuleSignature` die Datei finden.

**Schritt 4: Eine Datei mit einem zweiten Zertifikat signieren.** Das zweite Zertifikat steht für jemand anderen, der eine Datei der Kopie neu signiert hat. Die Tests suchen es unter genau diesem Betreff.

```powershell
New-SelfSignedCertificate -Type CodeSigningCert -Subject "CN=Kurs Signatur Fremd $env:USERNAME" -CertStoreLocation Cert:\CurrentUser\My
```

Signieren Sie damit in der Kopie eine unveränderte Datei neu, zum Beispiel `Public\Get-ImportServerState.ps1`. Was meldet `Status` für diese Datei, was für die Dateien mit Ihrem Zertifikat aus Schritt 1?

**Ziel, zweiter Teil.** `Test-ModuleSignature` bekommt den Parameter `-Thumbprint` für den Fingerabdruck des Zertifikats, mit dem die Dateien signiert sein sollen, und jedes Objekt eine vierte Eigenschaft `ExpectedSigner`: `$true`, wenn die Datei mit genau diesem Zertifikat signiert ist, `$false`, wenn ein anderes Zertifikat sie signiert hat oder sie keine Signatur trägt. Ohne `-Thumbprint` bleibt `ExpectedSigner` leer (`$null`).

**Bausteine.** `Get-ChildItem -Recurse -File`, der Operator `-in`, `Get-AuthenticodeSignature` mit der Eigenschaft `SignerCertificate`, `$PSBoundParameters`. Zum Signieren `Set-AuthenticodeSignature -HashAlgorithm SHA256` (Folie zu `Set-AuthenticodeSignature`), das Zertifikat holt `Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert`.

**Entscheiden Sie:** Woran erkennt jemand, der den Bericht von `Test-ModuleSignature` liest, ob eine Datei so ausgeliefert werden darf? Reicht `Status` dafür?

**Prüfen.**

```powershell
Test-ModuleSignature -Path .\arbeit\auslieferung\MeasurementTools | Format-Table
Invoke-Pester .\tests\TeilA-Sicherheit.Tests.ps1 -Output Detailed
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Die erste Fassung sieht nur in den Stamm des Ordners. Das Skriptmodul lädt beim Import aber auch jede Datei unter `Public` und `Private`: Auch sie führt PowerShell aus, auch sie braucht eine Signatur, und auch in ihr kann jemand etwas ändern. Der volle Pfad jeder Datei beginnt mit dem vollen Pfad des Modulordners.

Die Tests legen neben die Kopie des Moduls eine Formatdatei mit der Endung `.ps1xml`, die keine Signatur hat, und eine Textdatei. Liegt Ihr zweites Zertifikat aus Schritt 4 im Speicher, signieren die Tests damit `Public\Get-ImportServerState.ps1` neu.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

Mit `-Recurse` findet `Get-ChildItem` auch die Dateien unter `Public` und `Private`; die Endung steht in der Eigenschaft `Extension`. Für `File` vergleichen Sie `FullName` der Datei mit `FullName` des Modulordners: Der vordere Teil ist bei allen Dateien derselbe. Betreff und Fingerabdruck des Zertifikats stehen in `SignerCertificate` im Ergebnis von `Get-AuthenticodeSignature`, in den Eigenschaften `Subject` und `Thumbprint`; ohne Signatur ist `SignerCertificate` leer. Ob `-Thumbprint` beim Aufruf angegeben war, sagt `$PSBoundParameters`.

`Set-AuthenticodeSignature -FilePath` nimmt mehrere Pfade auf einmal.

</details>

### Aufgabe A2: Anmeldedaten ablegen

Das nächtliche Skript meldet sich mit dem Konto `svc-import` an der Freigabe von `db-nord-01` an, einem Ziel mit Windows-Anmeldung. Das Passwort soll nicht im Skript stehen und nicht im Klartext auf der Platte liegen. `Save-ServiceCredential` legt Anmeldedaten mit `Export-Clixml` als Datei ab, `Get-ServiceCredential` liest sie wieder. Der Trainer hat für die Übung schon Anmeldedaten abgelegt: `vorgabe\zugang-trainer.xml`.

**Erst ansehen.** Ein beliebiger Testwert als Passwort genügt.

```powershell
Import-Module .\start\MeasurementTools -Force
$credential = Get-Credential -UserName svc-import -Message 'Ein Testwert genügt'
Save-ServiceCredential -Name ImportDienst -Credential $credential
$null = New-Item -Path .\arbeit -ItemType Directory -Force
Save-ServiceCredential -Name ImportDienst -Credential $credential -Path .\arbeit
Get-ServiceCredential -Name ImportDienst -Path .\arbeit
Get-ServiceCredential -Name GibtEsNicht -Path .\arbeit
Get-ServiceCredential -Name zugang-trainer -Path .\vorgabe
```

Öffnen Sie `arbeit\ImportDienst.xml` und `vorgabe\zugang-trainer.xml` in VS Code und vergleichen Sie. Lesen Sie die Meldungen der letzten beiden Zeilen: Wüsste jemand, der morgens das Protokoll des nächtlichen Skripts liest, was zu tun ist?

**Ziel.** `Save-ServiceCredential` legt den Ablageordner an, wenn es ihn noch nicht gibt, und ersetzt Anmeldedaten, die unter demselben Namen schon liegen. `Get-ServiceCredential` liefert die abgelegten Anmeldedaten als `PSCredential`. Kann es nichts liefern, endet der Aufruf mit einem Fehler, den `try` und `catch` fangen, und gibt nichts aus. Die Meldung ist eine eigene, nicht die von `Import-Clixml`: Sie nennt den Namen, sagt, woran es liegt, und sagt, was zu tun ist. Sie unterscheidet zwei Fälle: Unter dem Namen ist nichts abgelegt, oder die Datei ist da und lässt sich nicht lesen, so wie `zugang-trainer.xml`. Finden Sie heraus, warum sich die Datei des Trainers bei Ihnen nicht lesen lässt.

**Bausteine.** `Test-Path`, `try` und `catch` mit `-ErrorAction Stop`, `$_.Exception` und ihre `InnerException`, `throw` oder `$PSCmdlet.ThrowTerminatingError()`.

**Prüfen.**

```powershell
Get-ServiceCredential -Name zugang-trainer -Path .\vorgabe
Get-ServiceCredential -Name GibtEsNicht -Path .\arbeit
Invoke-Pester .\tests\TeilA-Sicherheit.Tests.ps1 -Output Detailed
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Ihre eigene Datei lässt sich lesen, die des Trainers nicht. Beide hat `Export-Clixml` geschrieben, beide sehen gleich aus. Wer hat die eine abgelegt, wer die andere, und wo? Wenn Sie neben jemandem sitzen: Lesen Sie die Datei Ihres Nachbarn mit Ihrem Befehl.

Welche Ausnahme hinter der Meldung von `Import-Clixml` steckt, sehen Sie mit `$Error[0].Exception.GetType().FullName`.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

Die Hilfe zu `ConvertFrom-SecureString` beschreibt im Abschnitt zum Parameter `-Key`, womit PowerShell ein `SecureString` verschlüsselt, wenn kein Schlüssel angegeben ist. `Export-Clixml` schreibt das Passwort eines `PSCredential` auf diesem Weg.

Eine Ausnahme kann eine andere als `InnerException` tragen. Eine Schleife `for ($inner = $_.Exception; $inner; $inner = $inner.InnerException) { … }` geht die Kette ab, `-is` prüft den Typ.

</details>

**Danach: dasselbe Geheimnis im Tresor.** SecretManagement und SecretStore kommen aus der PowerShell Gallery. PowerShell fragt bei der Installation, ob Sie der Quelle trauen; bestätigen Sie mit `Y`.

```powershell
Install-PSResource -Name Microsoft.PowerShell.SecretManagement, Microsoft.PowerShell.SecretStore -Scope CurrentUser
Register-SecretVault -Name KursTresor -ModuleName Microsoft.PowerShell.SecretStore -DefaultVault
Get-SecretVault | Format-Table Name, ModuleName, IsDefault
```

Legen Sie Ihre Anmeldedaten aus `$credential` unter dem Namen `ImportDienst` im Tresor ab (Folie zu SecretStore). Beim ersten Befehl, der den Tresor anfasst, legt SecretStore seine Ablage an und fragt nach einem neuen Passwort für den Tresor. Die Rückfrage beginnt so:

```text
Creating a new Microsoft.PowerShell.SecretStore vault. A password is required by the current store configuration.
Enter password:
```

Öffnen Sie dann eine neue PowerShell (in VS Code ein neues Terminal), wechseln Sie in den Ordner der Übung und holen Sie die Anmeldedaten dort wieder aus dem Tresor. SecretStore fragt in der neuen Sitzung nach dem Passwort des Tresors. Diesen Teil prüft kein Test: Vergleichen Sie mit diesen Ausgaben.

```powershell
Get-SecretVault | Format-Table Name, ModuleName, IsDefault
Get-SecretInfo -Name ImportDienst | Format-List Name, Type, VaultName
(Get-Secret -Name ImportDienst).UserName
```

```text
Name       ModuleName                       IsDefault
----       ----------                       ---------
KursTresor Microsoft.PowerShell.SecretStore      True

Name      : ImportDienst
Type      : PSCredential
VaultName : KursTresor

svc-import
```

### Zusatzaufgabe A: Dem eigenen Zertifikat vertrauen

**Diese Aufgabe ändert die Vertrauensspeicher Ihres Benutzers.** Ihr Windows vertraut danach allem, was mit Ihrem Zertifikat signiert ist, und es fragt nach, bevor es das Zertifikat in den Speicher `Root` legt. Machen Sie die Aufgabe nur, wenn Sie das an diesem Rechner dürfen. Am Ende des Abschnitts stehen die Befehle, die alles zurücknehmen.

**Ziel.** `Test-ModuleSignature` meldet für die signierten, unveränderten Dateien der Kopie `Valid`. Das Modul aus `arbeit\auslieferung\MeasurementTools` lädt in einer PowerShell mit der Ausführungsrichtlinie `AllSigned`:

```powershell
pwsh -NoProfile -ExecutionPolicy AllSigned -Command "Import-Module .\arbeit\auslieferung\MeasurementTools; Get-Command -Module MeasurementTools"
```

**Bausteine.** `Export-Certificate` schreibt den öffentlichen Teil des Zertifikats in eine Datei, `Import-Certificate` legt ihn in einen Speicher. Die beiden Speicher heißen `Cert:\CurrentUser\Root` und `Cert:\CurrentUser\TrustedPublisher` (Folie Herausgeber vertrauen).

<details>
<summary>Hinweis: die Richtung</summary>

`Root` macht den Aussteller vertrauenswürdig, `TrustedPublisher` den Herausgeber. `AllSigned` braucht beides, wenn die PowerShell nicht nachfragen kann. Die Datei, die Sie in Schritt 3 von Aufgabe A1 geändert haben, braucht vorher eine neue Signatur, ebenso die Datei aus Schritt 4: Dem zweiten Zertifikat vertraut Ihr Rechner nicht.

</details>

**Zurücknehmen.** Entfernt Ihr Zertifikat aus beiden Vertrauensspeichern. Beim Speicher `Root` fragt Windows auch hier nach.

```powershell
Get-ChildItem -Path Cert:\CurrentUser\Root, Cert:\CurrentUser\TrustedPublisher |
    Where-Object Subject -eq "CN=Kurs Signatur $env:USERNAME" |
    Remove-Item
```

## Teil B: Fernabfrage

Die vier Importserver `imp-nord-01`, `imp-sued-01`, `imp-west-01` und `imp-ost-01` laufen unter Linux mit PowerShell 7.6. Auf jedem Server führt der Importdienst seinen Stand in der Datei `/srv/import/dienst.json` und schreibt seine Logs nach `/srv/import/logs`. Sie verbinden sich über SSH mit Ihrem Kurskonto. Lesen dürfen Sie dort alles unter `/srv/import`, schreiben nur in Ihrem eigenen Ordner.

### Sitzungen aufbauen

**1. Die Einträge der Server in `~\.ssh\config`.** Diese Zeilen hängen die vier Einträge der Vorlage an Ihre Datei an; gibt es die Datei noch nicht, entsteht sie dabei.

```powershell
$null = New-Item -Path ~\.ssh -ItemType Directory -Force
$entries = Get-Content -Path .\vorgabe\ssh-config-kursserver.txt
Add-Content -Path ~\.ssh\config -Value (@('') + $entries)
code "$HOME\.ssh\config"
```

Ersetzen Sie in der Datei viermal `<Kurskonto>` durch Ihr Kurskonto und speichern Sie.

**2. Vier Sitzungen.**

```powershell
$servers = 'imp-nord-01', 'imp-sued-01', 'imp-west-01', 'imp-ost-01'
$sessions = foreach ($server in $servers) { New-PSSession -HostName $server }
$sessions
```

Beim ersten Verbinden mit jedem Server fragt `ssh`, ob Sie dem Schlüssel des Servers trauen: Vergleichen Sie den Fingerabdruck mit dem, den der Trainer nennt, und antworten Sie mit `yes`. Danach fragt `ssh` nach Ihrem Passwort, je Server einmal. Erwartet sind vier Sitzungen mit dem Zustand `Opened`.

Die Sitzungen bleiben offen, solange diese PowerShell läuft. Nach einem Neustart der Konsole bauen Sie sie mit Schritt 2 neu auf.

**3. Die Selbstkontrolle für Teil B.**

```powershell
Import-Module .\start\MeasurementTools -Force
$container = New-PesterContainer -Path .\tests\TeilB-Fernabfrage.Tests.ps1 -Data @{ Session = $sessions }
Invoke-Pester -Container $container -Output Detailed
```

Vor der ersten Aufgabe lautet die letzte Zeile `Tests Passed: 4, Failed: 8, Skipped: 6`. Die sechs Tests zu Aufgabe B3 laufen erst, wenn eine der übergebenen Sitzungen geschlossen ist: Das ist Schritt 1 dieser Aufgabe. Ohne Sitzungen sind alle Tests zu Teil B übersprungen. Die Tests lesen auf den Servern nur, und Ihre Sitzungen bleiben, wie sie sind.

### Aufgabe B1: Vier Sitzungen, ein Stand

Wer morgens wissen will, ob der Importdienst überall bereit ist, soll eine Tabelle bekommen, keine vier Texte.

**Erst ansehen.**

```powershell
Get-ImportServerState -Session $sessions
```

Was kommt zurück, und was könnte ein Skript damit anfangen, ohne den Text zu lesen? Lesen Sie danach `Get-ImportServerState.ps1`.

**Ziel.** `Get-ImportServerState` liefert je Sitzung genau ein Objekt mit genau den Eigenschaften `Server`, `Site`, `Version`, `Status` und `QueueLength`, in dieser Reihenfolge. `Server` ist der Name, den der Server sich selbst gibt. `Site` ist der Wert von `Standort` aus `dienst.json`, `QueueLength` der Wert von `Warteschlange`, als ganze Zahl; die Werte bleiben, wie sie in der Datei stehen. Die Objekte kommen in der Reihenfolge, in der die Sitzungen übergeben wurden. Der Befehl fragt die Server gleichzeitig ab, nicht einen nach dem anderen.

**Bausteine.** `Invoke-Command` mit mehreren Sitzungen auf einmal (Folie Viele Ziele, ein Aufruf), `ConvertFrom-Json`, `[pscustomobject]`, `[Environment]::MachineName`.

**Entscheiden Sie:** Wo wird aus dem Text ein Objekt: auf dem Server oder bei Ihnen?

**Prüfen.** Welcher Server weicht ab?

```powershell
Get-ImportServerState -Session $sessions | Format-Table
Invoke-Pester -Container $container -Output Detailed
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Die erste Fassung fragt in einer Schleife einen Server nach dem anderen. Ein einziger Aufruf von `Invoke-Command` nimmt alle Sitzungen auf einmal. Die Antworten kommen dann in der Reihenfolge, in der die Server fertig werden: Woran erkennen Sie, aus welcher Sitzung ein Ergebnis stammt? Sehen Sie sich an, welche Eigenschaften `Invoke-Command` an jedes Ergebnis hängt. Eine davon ist dafür nicht verlässlich: Zwei Sitzungen können zum selben Rechnernamen führen.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

`RunspaceId` an jedem Ergebnis ist die `InstanceId` der Sitzung, aus der es stammt. Eine Schleife über `$Session` in der Reihenfolge der Eingabe sucht zu jeder Sitzung ihr Ergebnis. Ein neues `[pscustomobject]` mit genau den fünf Eigenschaften lässt `PSComputerName`, `RunspaceId` und `PSShowComputerName` hinter sich.

</details>

### Aufgabe B2: Vor Ort filtern

Das Team will wissen, wie viele Fehlereinträge die Logs jedes Servers haben und welche Fehlercodes vorkommen. Die erste Fassung zählt richtig, aber sie holt dafür jede Zeile jedes Logs über die Leitung.

**Erst messen.** Wie viele Objekte kommen über die Leitung, wenn alle Zeilen geholt werden?

```powershell
@(Invoke-Command -Session $sessions -ScriptBlock { Get-Content -Path /srv/import/logs/*.log }).Count
Get-ImportErrorSummary -Session $sessions
```

Die Zahlen der ersten Fassung stimmen: 5, 3, 1 und 2 Fehlereinträge, zusammen 11.

**Ziel.** `Get-ImportErrorSummary` liefert je Sitzung genau ein Objekt mit genau den Eigenschaften `Server`, `ErrorCount`, `Codes` und `Problem`, in dieser Reihenfolge. `Server` ist der Name, den der Server sich selbst gibt. `ErrorCount` ist die Zahl der Einträge mit der Stufe `ERROR`, `Codes` sind die Fehlercodes dieser Einträge, jeder einmal, sortiert. `Problem` bleibt in dieser Aufgabe leer; Aufgabe B3 füllt es. Über die Leitung kommt je Server nur sein Ergebnis, nicht die Zeilen der Logs. Reihenfolge und Gleichzeitigkeit wie in Aufgabe B1.

**Bausteine.** `Select-String`, ein Muster mit einer Gruppe für den Code (`Code=E4031`), `Sort-Object -Unique`, die Zuordnung der Ergebnisse aus Aufgabe B1.

**Prüfen.**

```powershell
Get-ImportErrorSummary -Session $sessions | Format-Table
Invoke-Pester -Container $container -Output Detailed
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Alles, was im Skriptblock von `Invoke-Command` steht, läuft auf dem Server. Was der Block ausgibt, kommt über die Leitung. Lassen Sie den Server zählen und geben Sie nur ein Objekt je Server aus.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

`Select-String` durchsucht auf dem Server alle Logs in einem Aufruf: `-Path` nimmt ein Muster mit `*`. In `-Pattern` ist die eckige Klammer ein Sonderzeichen und braucht davor `\`. Den Code holt `-match` mit einer benannten Gruppe aus jeder Zeile; was die Gruppe gefunden hat, steht danach in `$Matches`. `[Environment]::MachineName` ist der Name des Servers.

</details>

### Aufgabe B3: Ein Ziel fällt aus

Nachts kann ein Server nicht erreichbar oder eine Sitzung abgebrochen sein. Das Skript soll trotzdem für jeden Server eine Zeile schreiben und für die übrigen Server die Zahlen.

**Schritt 1: Eine Sitzung schließen.** Die Sitzung bleibt in `$sessions`, nur ihr Zustand ändert sich.

```powershell
Remove-PSSession -Session $sessions[1]
$sessions | Format-Table ComputerName, State
```

**Erst ansehen.** Was liefert die erste Fassung jetzt, und was fehlt? Was liefert `Invoke-Command` mit derselben Liste?

```powershell
Get-ImportErrorSummary -Session $sessions
Invoke-Command -Session $sessions -ScriptBlock { [Environment]::MachineName }
```

**Ziel.** `Get-ImportErrorSummary` liefert je Sitzung genau ein Objekt, auch für die geschlossene, in der Reihenfolge der Sitzungen. Für einen Server, der ausfällt, nennt `Server` den Server, `ErrorCount` bleibt leer (`$null`, keine 0), `Codes` ist leer, und `Problem` sagt, was nicht geklappt hat. Der Befehl schreibt dafür keinen Fehler und bricht nicht ab: Der Ausfall steht im Ergebnis. Dasselbe gilt, wenn der Befehl auf einem Server scheitert. Für die offenen Sitzungen bleibt alles wie in Aufgabe B2, mit leerem `Problem`.

**Bausteine.** `$session.State`, `try` und `catch`, `-ErrorAction` und `-ErrorVariable`, das Muster "je Eingabe genau ein Ergebnis" aus Teil V.

**Prüfen.** Mit der geschlossenen Sitzung in `$sessions`:

```powershell
Get-ImportErrorSummary -Session $sessions | Format-Table
$container = New-PesterContainer -Path .\tests\TeilB-Fernabfrage.Tests.ps1 -Data @{ Session = $sessions }
Invoke-Pester -Container $container -Output Detailed
```

Danach öffnen Sie die Sitzung neu: `$sessions[1] = New-PSSession -HostName imp-sued-01`.

<details>
<summary>Hinweis 1: die Richtung</summary>

Eine geschlossene Sitzung in der Liste lässt `Invoke-Command` einen Fehler schreiben und für sie nichts liefern. Steht nur sie in der Liste, bricht der Aufruf ab. Wissen Sie vor dem Aufruf, welche Sitzungen offen sind, müssen Sie den Fehler nicht erst abfangen.

Ein Fehler auf dem Server kommt als Fehler zurück, nicht als Ergebnis. Wer ihn im Skriptblock fängt, kann das Objekt für diesen Server trotzdem bauen.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

`$Session | Where-Object State -eq 'Opened'` sind die Sitzungen, die einen Aufruf bekommen. Für jede andere entsteht das Objekt bei Ihnen, mit `$current.ComputerName` als `Server` und dem Zustand der Sitzung in `Problem`. Im Skriptblock: `try { … } catch { $problem = $_.Exception.Message }` und danach ein Objekt mit `ErrorCount = $null`.

</details>

### Zusatzaufgabe B: Schlüssel statt Passwort

Das nächtliche Skript auf dem Windows-Server holt den Stand der Importserver über SSH und kann dabei kein Passwort eintippen. Die Anmeldedaten aus Aufgabe A2 helfen hier nicht: Mit `-HostName` nehmen `New-PSSession` und `Invoke-Command` kein `-Credential`.

**Ziel.** Sie haben ein eigenes Schlüsselpaar. Der öffentliche Teil liegt auf allen vier Servern in Ihrem Konto. `New-PSSession -HostName imp-nord-01 -KeyFilePath ~\.ssh\uebung6_ed25519` öffnet eine Sitzung ohne Rückfrage, an jedem der vier Server.

**Bausteine.** `ssh-keygen -t ed25519 -f "$HOME\.ssh\uebung6_ed25519"` legt das Schlüsselpaar an; bei der Frage nach einer Passphrase zweimal Enter, dann hat der Schlüssel keine. Der öffentliche Teil steht in der Datei mit der Endung `.pub`. Auf einem Linux-Server gehört er als eine Zeile in die Datei `~/.ssh/authorized_keys` des Kontos. Ihre offenen Sitzungen bringen ihn dorthin (Folie Daten und Code in die Sitzung geben).

Der private Schlüssel ist so viel wert wie Ihr Passwort: Er bleibt in Ihrem Ordner `.ssh` und geht an niemanden. Im Betrieb begrenzen Sie einen Schlüssel ohne Passphrase in seiner Zeile in `authorized_keys`: `from="…"` vor dem Schlüssel lässt ihn nur von den genannten Adressen aus gelten, `command="…"` lässt mit ihm nur diesen einen Befehl laufen (`man sshd`, Abschnitt AUTHORIZED_KEYS FILE FORMAT).

<details>
<summary>Hinweis: die Bausteine</summary>

`$using:publicKey` bringt den Text in den Skriptblock. Eine Methode lässt sich an `$using:` nicht anhängen: `$using:publicKey.Trim()` ist ein Fehler, `($using:publicKey).Trim()` geht. `New-Item -ItemType Directory -Force` legt den Ordner `~/.ssh` an, wenn er fehlt, `Add-Content` hängt die Zeile an.

</details>

## Wenn etwas hakt

- **Eine Änderung wirkt nicht:** Modul mit `Import-Module .\start\MeasurementTools -Force` neu laden.
- **Die Tests zu Aufgabe A1 sind übersprungen:** Schritt 1 von Aufgabe A1 fehlt, oder das Zertifikat hat einen anderen Betreff. `Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert | Format-List Subject, NotAfter` zeigt, was im Speicher liegt.
- **Die Tests zu Teil B sind übersprungen:** Pester bekam keine offene Sitzung. Rufen Sie die Tests mit `New-PesterContainer … -Data @{ Session = $sessions }` auf, und prüfen Sie mit `$sessions`, ob die Sitzungen offen sind.
- **`ssh: Could not resolve hostname imp-nord-01`:** Die Einträge fehlen in `~\.ssh\config` oder stehen in einer anderen Datei. `Get-Content ~\.ssh\config` zeigt, was dort steht.
- **Die Verbindung bricht nach etwa zehn Sekunden ab** (`The SSH transport process has abruptly terminated causing this remote session to break.`): Prüfen Sie, ob Ihr Netz den Port durchlässt: `Test-Connection -TargetName gitlab.devadze.de -TcpPort 2201`. Meldet der Befehl `False`, sperrt das Netz den Port, und an Ihrer `~\.ssh\config` liegt es nicht. Sagen Sie es dem Trainer.
- **Die Anmeldung scheitert:** Kurskonto in `~\.ssh\config` und Passwort prüfen. Nach drei falschen Passwörtern bricht `ssh` ab; ein neuer Aufruf von `New-PSSession` fragt wieder.
- **Eine Sitzung hat den Zustand `Broken` oder `Closed`** (etwa nach dem Ruhezustand des Rechners): Schritt 2 unter "Sitzungen aufbauen" noch einmal.
- **Skripte starten nicht (Ausführungsrichtlinie):** `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`, wie in Übung 1. Das hilft nicht, wenn eine Gruppenrichtlinie die Richtlinie setzt: Dann zeigt `Get-ExecutionPolicy -List` einen Wert bei `MachinePolicy` oder `UserPolicy`, und der gilt vor `Process`. Steht dort `AllSigned`, laufen nur signierte Skripte; sagen Sie es dem Trainer.

## Nach dem Kurs aufräumen

Diese Zeilen entfernen, was die Übung auf Ihrem Rechner und auf den Servern hinterlässt. Der erste Befehl entfernt die beiden Zertifikate aus Aufgabe A1 samt ihren privaten Schlüsseln aus Ihrem Speicher; ohne `-DeleteKey` bliebe der Schlüssel als Datei in Ihrem Profil liegen. Wenn Sie die Zusatzaufgabe A gemacht haben, führen Sie vorher die Zeilen unter "Zurücknehmen" aus. Die Zeile mit `Remove-Secret` fragt nach dem Passwort des Tresors, in einer neuen PowerShell immer. `ssh-keygen -R` entfernt die Schlüssel der vier Server aus `~\.ssh\known_hosts` und sichert den alten Stand in `known_hosts.old`.

Wer die Zusatzaufgabe B gemacht hat, entfernt zuerst den öffentlichen Schlüssel von den vier Servern, solange die Sitzungen noch offen sind, und entfernt danach das Schlüsselpaar:

```powershell
$publicKey = Get-Content -Path "$HOME\.ssh\uebung6_ed25519.pub" -Raw
Invoke-Command -Session $sessions -ScriptBlock {
    $file = Join-Path $HOME '.ssh/authorized_keys'
    $keep = @(Get-Content -Path $file | Where-Object { $_ -ne ($using:publicKey).Trim() })
    Set-Content -Path $file -Value $keep
}
Remove-Item -Path "$HOME\.ssh\uebung6_ed25519", "$HOME\.ssh\uebung6_ed25519.pub"
```

Danach für alle:

```powershell
Get-ChildItem -Path Cert:\CurrentUser\My |
    Where-Object Subject -in "CN=Kurs Signatur $env:USERNAME", "CN=Kurs Signatur Fremd $env:USERNAME" |
    ForEach-Object { Remove-Item -Path "Cert:\CurrentUser\My\$($_.Thumbprint)" -DeleteKey }
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'MeasurementTools') -Recurse -Force -ErrorAction SilentlyContinue
Remove-Secret -Name ImportDienst -Vault KursTresor
Unregister-SecretVault -Name KursTresor
Get-PSSession | Remove-PSSession
2201..2204 | ForEach-Object { ssh-keygen -R "[gitlab.devadze.de]:$_" }
```

`Unregister-SecretVault` meldet den Tresor nur ab: Die Dateien von SecretStore und die beiden Module bleiben. Haben Sie SecretStore nur für den Kurs eingerichtet und vorher nicht benutzt, entfernen diese Zeilen auch das, in einer neuen PowerShell, in der die Module nicht geladen sind:

```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Microsoft\PowerShell\secretmanagement\localstore') -Recurse -Force
Uninstall-PSResource -Name Microsoft.PowerShell.SecretStore -Scope CurrentUser
Uninstall-PSResource -Name Microsoft.PowerShell.SecretManagement -Scope CurrentUser
```

Die vier Einträge `Host imp-…` löschen Sie von Hand aus `~\.ssh\config`.
