# Übung 6: erwartete Ergebnisse

Zum Vergleichen während und nach der Arbeit. Die Seite zeigt, was herauskommen soll, nicht den Weg dorthin.

**Was genau stimmen muss und was abweichen darf**

- Alle Zahlen sind exakt. Die Daten auf den vier Importservern sind für alle dieselben, es gibt keine Toleranz.
- Nummer und Name einer Sitzung (`Id`, `Name`), `RunspaceId`, Pfade, Ihr Benutzername, Spaltenbreiten und die Laufzeiten in der Ausgabe von Pester weichen ab.
- Meldungen von PowerShell stehen hier englisch. Unter Windows meldet PowerShell 7.6 in der Anzeigesprache Ihres Windows.
- Den Wortlaut Ihrer eigenen Meldungen bestimmen Sie. Diese Seite nennt nur, was eine Meldung enthalten muss.
- Stellen, die unter Windows noch nicht gemessen sind, sagen das. Der Trainer trägt die Werte nach.

## Ausgangslage

```powershell
Import-Module .\start\MeasurementTools -Force
Get-Command -Module MeasurementTools
```

```text
CommandType     Name                                               Version    Source
-----------     ----                                               -------    ------
Function        Get-ImportErrorSummary                             0.1.0      MeasurementTools
Function        Get-ImportServerState                              0.1.0      MeasurementTools
Function        Get-MeasurementSummary                             0.1.0      MeasurementTools
Function        Get-ServiceCredential                              0.1.0      MeasurementTools
Function        Import-MeasurementFile                             0.1.0      MeasurementTools
Function        Save-ServiceCredential                             0.1.0      MeasurementTools
Function        Test-Measurement                                   0.1.0      MeasurementTools
Function        Test-ModuleSignature                               0.1.0      MeasurementTools
```

## Selbstkontrolle: Zählung nach jeder Aufgabe

Teil A, unter Windows:

```powershell
Invoke-Pester .\tests\TeilA-Sicherheit.Tests.ps1 -Output Detailed
```

| Stand | `Tests Passed` | `Failed` | `Skipped` | Aufgabe A1 | Aufgabe A2 |
|---|---|---|---|---|---|
| vor Schritt 1 von Aufgabe A1 | 7 | 3 | 14 | übersprungen | 7 von 10 |
| nach Schritt 1 | 10 | 13 | 1 | 3 von 14, einer übersprungen | 7 von 10 |
| nach Schritt 4 | 10 | 14 | 0 | 3 von 14 | 7 von 10 |
| nach Aufgabe A1 | 21 | 3 | 0 | 14 von 14 | 7 von 10 |
| nach Aufgabe A2 | 24 | 0 | 0 | 14 von 14 | 10 von 10 |

Die Zahlen zu Teil A sind unter Windows gemessen, die Musterlösung in zwei Läufen gleich. Der eine übersprungene Test nach Schritt 1 wartet auf das zweite Zertifikat aus Schritt 4.

Teil B, mit Ihren Sitzungen in `$sessions` (Teil B, "Sitzungen aufbauen"):

```powershell
$container = New-PesterContainer -Path .\tests\TeilB-Fernabfrage.Tests.ps1 -Data @{ Session = $sessions }
Invoke-Pester -Container $container -Output Detailed
```

| Stand | `Tests Passed` | `Failed` | `Skipped` | Aufgabe B1 | Aufgabe B2 | Aufgabe B3 |
|---|---|---|---|---|---|---|
| vor Aufgabe B1 | 4 | 8 | 6 | 1 von 5 | 3 von 7 | übersprungen |
| nach Aufgabe B1 | 8 | 4 | 6 | 5 von 5 | 3 von 7 | übersprungen |
| nach Aufgabe B2 | 12 | 0 | 6 | 5 von 5 | 7 von 7 | übersprungen |
| nach Aufgabe B2, eine Sitzung geschlossen (Schritt 1 von Aufgabe B3) | 12 | 6 | 0 | 5 von 5 | 7 von 7 | 0 von 6 |
| nach Aufgabe B3, eine Sitzung geschlossen | 18 | 0 | 0 | 5 von 5 | 7 von 7 | 6 von 6 |

Mit einer geschlossenen Sitzung laufen die Tests zu Aufgabe B1 und B2 mit den drei offenen Sitzungen. Ohne Sitzungen sind alle 18 Tests zu Teil B übersprungen. Die Zahlen zu Teil B sind am Mac gegen Kopien der Kursserver und unter Windows gegen die Kursserver gemessen, mit denselben Werten. Die Zählung gilt, wenn Sie die Aufgaben in dieser Reihenfolge lösen. Fertig ist eine Aufgabe erst, wenn ihr Block vollständig aus `[+]` besteht.

## Aufgabe A1

**Erst ansehen.** Die Kopie unter `arbeit\auslieferung\MeasurementTools` hat elf Skriptdateien: das Manifest und das Skriptmodul im Stamm, eine Datei unter `Private`, acht unter `Public`. Die erste Fassung meldet zwei Zeilen, `MeasurementTools.psd1` und `MeasurementTools.psm1`.

**Nach der Aufgabe.** Elf Zeilen, für jede Skriptdatei eine. In `File` stehen diese Pfade:

```text
MeasurementTools.psd1
MeasurementTools.psm1
Private\ConvertTo-MeasurementValue.ps1
Public\Get-ImportErrorSummary.ps1
Public\Get-ImportServerState.ps1
Public\Get-MeasurementSummary.ps1
Public\Get-ServiceCredential.ps1
Public\Import-MeasurementFile.ps1
Public\Save-ServiceCredential.ps1
Public\Test-Measurement.ps1
Public\Test-ModuleSignature.ps1
```

Jede signierte, unveränderte Datei hat den Status `UnknownError`: signiert und unverändert, aber Ihr Rechner vertraut dem Zertifikat nicht. `Signer` ist `CN=Kurs Signatur <Ihr Benutzername>`. Nach Schritt 3 hat die geänderte Datei den Status `HashMismatch`, alle anderen bleiben bei `UnknownError`. Eine Datei ohne Signatur hätte `NotSigned` und einen leeren `Signer`. Nach Schritt 4 hat auch die Datei mit dem zweiten Zertifikat `UnknownError`; ihr `Signer` ist `CN=Kurs Signatur Fremd <Ihr Benutzername>`. Ohne `-Thumbprint` ist `ExpectedSigner` in jeder Zeile leer.

**Mit `-Thumbprint`.** In diesem Beispiel ist `Private\ConvertTo-MeasurementValue.ps1` die Datei aus Schritt 3 und `Public\Get-ImportServerState.ps1` die aus Schritt 4.

```powershell
$own = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert | Where-Object Subject -eq "CN=Kurs Signatur $env:USERNAME"
Test-ModuleSignature -Path .\arbeit\auslieferung\MeasurementTools -Thumbprint $own.Thumbprint | Format-Table File, Status, ExpectedSigner
```

```text
File                                   Status       ExpectedSigner
----                                   ------       --------------
MeasurementTools.psd1                  UnknownError           True
MeasurementTools.psm1                  UnknownError           True
Private\ConvertTo-MeasurementValue.ps1 HashMismatch           True
Public\Get-ImportErrorSummary.ps1      UnknownError           True
Public\Get-ImportServerState.ps1       UnknownError          False
Public\Get-MeasurementSummary.ps1      UnknownError           True
Public\Get-ServiceCredential.ps1       UnknownError           True
Public\Import-MeasurementFile.ps1      UnknownError           True
Public\Save-ServiceCredential.ps1      UnknownError           True
Public\Test-Measurement.ps1            UnknownError           True
Public\Test-ModuleSignature.ps1        UnknownError           True
```

Die geänderte Datei trägt weiter die Signatur Ihres Zertifikats: `ExpectedSigner` ist `True`, `Status` sagt, dass sie nicht mehr passt. Eine Datei ohne Signatur hätte `False`. Unter Windows gemessen: Auch für die geänderte Datei liefert `Get-AuthenticodeSignature` das Zertifikat in `SignerCertificate`, mit demselben Fingerabdruck.

## Aufgabe A2

**Erst ansehen.** Mit der ersten Fassung endet die erste Zeile mit `Save-ServiceCredential` mit einem Fehler: Den Ablageordner gibt es noch nicht. Mit `-Path .\arbeit` entsteht die Datei `arbeit\ImportDienst.xml`. Darin steht der Benutzername lesbar, das Passwort als lange Folge von Hexadezimalzeichen. `Get-ServiceCredential -Name ImportDienst -Path .\arbeit` liefert:

```text
UserName                       Password
--------                       --------
svc-import System.Security.SecureString
```

`GibtEsNicht` und `zugang-trainer` enden beide mit einem Fehler, in der ersten Fassung mit der Meldung von `Import-Clixml`.

**Nach der Aufgabe.** `GibtEsNicht` und `zugang-trainer` enden beide mit einem Fehler in Ihrem eigenen Wortlaut. Jede Meldung nennt den Namen, sagt, woran es liegt und was zu tun ist. Die beiden Meldungen unterscheiden sich. Ein `try` um den Aufruf fängt den Fehler, und der Aufruf gibt nichts aus.

**Tresor.** In einer neuen PowerShell, nach dem Passwort des Tresors:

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

## Zusatzaufgabe A

`Test-ModuleSignature` meldet für jede signierte, unveränderte Datei `Valid`. Der Aufruf mit `pwsh -NoProfile -ExecutionPolicy AllSigned` aus dem README fragt nicht nach und zeigt die acht Befehle der Ausgangslage. Beide Ausgaben sind mit dem Vertrauen im Speicher des Benutzers unter Windows noch nicht gemessen.

## Sitzungen aufbauen

```powershell
$sessions
```

```text
 Id Name            Transport ComputerName    ComputerType    State         ConfigurationName     Availability
 -- ----            --------- ------------    ------------    -----         -----------------     ------------
  2 Runspace1       SSH       imp-nord-01     RemoteMachine   Opened        DefaultShell             Available
  4 Runspace3       SSH       imp-sued-01     RemoteMachine   Opened        DefaultShell             Available
  6 Runspace5       SSH       imp-west-01     RemoteMachine   Opened        DefaultShell             Available
  8 Runspace7       SSH       imp-ost-01      RemoteMachine   Opened        DefaultShell             Available
```

## Aufgabe B1

**Erst ansehen.** Die erste Fassung liefert je Server den Text der Datei `dienst.json`, für `imp-nord-01`:

```text
{
  "Dienst": "ImportService",
  "Server": "IMP-NORD-01",
  "Standort": "Nord",
  "Version": "2.4.1",
  "Status": "Bereit",
  "Warteschlange": 12
}
```

**Nach der Aufgabe.**

```powershell
Get-ImportServerState -Session $sessions | Format-Table
```

```text
Server      Site Version Status QueueLength
------      ---- ------- ------ -----------
imp-nord-01 Nord 2.4.1   Bereit          12
imp-sued-01 Sued 2.4.1   Bereit          19
imp-west-01 West 2.3.9   Bereit          44
imp-ost-01  Ost  2.4.1   Bereit           7
```

Die Zeilen kommen in der Reihenfolge, in der die Sitzungen in `$sessions` stehen. `Server` ist der Name, den der Server sich selbst gibt, klein geschrieben wie in Aufgabe B2; die Datei `dienst.json` schreibt ihn groß. Unter Windows gegen die Kursserver gemessen.

## Aufgabe B2

**Erst messen.**

```powershell
@(Invoke-Command -Session $sessions -ScriptBlock { Get-Content -Path /srv/import/logs/*.log }).Count
Get-ImportErrorSummary -Session $sessions
```

```text
234

Server      ErrorCount
------      ----------
imp-nord-01          5
imp-sued-01          3
imp-west-01          1
imp-ost-01           2
```

Von den 234 Zeilen sind 11 Fehlereinträge.

**Nach der Aufgabe.**

```powershell
Get-ImportErrorSummary -Session $sessions | Format-Table
```

```text
Server      ErrorCount Codes                 Problem
------      ---------- -----                 -------
imp-nord-01          5 {E4012, E4031, E5003}
imp-sued-01          3 {E4031, E5003}
imp-west-01          1 {E5003}
imp-ost-01           2 {E4012, E4031}
```

Über alle vier Server: `E4031` sechsmal, `E5003` dreimal, `E4012` zweimal.

## Aufgabe B3

**Schritt 1.**

```powershell
Remove-PSSession -Session $sessions[1]
$sessions | Format-Table ComputerName, State
```

```text
ComputerName  State
------------  -----
imp-nord-01  Opened
imp-sued-01  Closed
imp-west-01  Opened
imp-ost-01   Opened
```

**Erst ansehen.** `Invoke-Command` mit derselben Liste liefert drei Namen und einen Fehler für die geschlossene Sitzung:

```text
Invoke-Command: Because the session state for session Runspace3, <InstanceId der Sitzung>, imp-sued-01 is not equal to Open, you cannot run a command in the session.  The session state is Closed.
imp-nord-01
imp-west-01
imp-ost-01
```

Die erste Fassung von `Get-ImportErrorSummary` schreibt mehrere Fehler. Lesen Sie die Zeilen der Tabelle dazwischen genau.

**Nach der Aufgabe.**

```powershell
Get-ImportErrorSummary -Session $sessions | Format-Table
```

```text
Server      ErrorCount Codes                 Problem
------      ---------- -----                 -------
imp-nord-01          5 {E4012, E4031, E5003}
imp-sued-01            {}                    <Ihre Meldung zur geschlossenen Sitzung>
imp-west-01          1 {E5003}
imp-ost-01           2 {E4012, E4031}
```

Kein Fehler in Rot. Die zweite Zeile im Ganzen:

```text
Server     : imp-sued-01
ErrorCount :
Codes      : {}
Problem    : <Ihre Meldung zur geschlossenen Sitzung>
```

## Zusatzaufgabe B

```powershell
$keySession = New-PSSession -HostName imp-nord-01 -KeyFilePath ~\.ssh\uebung6_ed25519
$keySession.State
```

```text
Opened
```

Ohne Frage nach dem Passwort, an jedem der vier Server.
