# Übung 5: erwartete Ergebnisse

Zum Vergleichen während und nach der Arbeit. Die Seite zeigt, was herauskommen soll, nicht den Weg dorthin.

**Was genau stimmen muss und was abweichen darf**

- Alle Zahlen zu den Daten sind exakt: Dateien, Messwerte, Summen, Status, Antwortzeiten der Server. Die Daten sind auf jedem Rechner dieselben, und `Get-ImportServiceStatus` liefert für denselben Namen immer denselben Stand.
- Die Werte in `ProcessId` sind auf jedem Rechner und bei jedem Aufruf andere.
- Laufzeiten nennt diese Seite nicht. Sie hängen vom Rechner ab, und zwei Aufgaben beginnen damit, dass Sie eine Laufzeit schätzen.
- Die Schreibweise von Zahlen hängt von der Kultur Ihrer Sitzung ab. Die Beispiele stammen aus einer Sitzung mit `de-DE`: Dezimalkomma. Unter `en-US` steht dort ein Dezimalpunkt.
- Wie viele Nachkommastellen eine Tabelle zeigt, legt die Regionseinstellung Ihres Rechners fest. Die Beispiele zeigen drei (`10636790,830`). Unter Windows sind zwei voreingestellt: Dort steht `10636790,83`. Der Wert ist derselbe.
- Pfade, Spaltenbreiten und die Laufzeiten in der Ausgabe von Pester weichen ab. Fehlermeldungen von PowerShell selbst stehen in der Sprache, in der Ihre PowerShell sie schreibt.

## Daten erzeugen

```powershell
.\New-CourseData.ps1
```

```text
Path             : <Ordner der Übung>\daten
MeasurementFiles : 36
MeasurementRows  : 51807
LogFiles         : 9
ServerRows       : 16
```

## Ausgangslage

```powershell
Import-Module .\start\MeasurementTools -Force
Get-Command -Module MeasurementTools
```

```text
CommandType     Name                                               Version    Source
-----------     ----                                               -------    ------
Function        Get-ImportServiceOverview                          0.1.0      MeasurementTools
Function        Get-ImportServiceStatus                            0.1.0      MeasurementTools
Function        Get-MeasurementSummary                             0.1.0      MeasurementTools
Function        Get-SiteSummary                                    0.1.0      MeasurementTools
Function        Get-StatusCount                                    0.1.0      MeasurementTools
Function        Import-MeasurementFile                             0.1.0      MeasurementTools
Function        Test-Measurement                                   0.1.0      MeasurementTools
```

```powershell
$files = Get-ChildItem .\daten\messwerte\*.csv
$servers = Import-Csv .\daten\server.csv -Delimiter ';'
$files | Get-SiteSummary | Format-Table
$files | Get-StatusCount
```

```text
Site FileCount RowCount InvalidCount          Sum ProcessId
---- --------- -------- ------------          --- ---------
Nord         9    12953           75 10636790,830     <PID>
Ost          9    12953           78 10333508,900     <PID>
Sued         9    12948           78  8668794,810     <PID>
West         9    12953           75 10956605,220     <PID>

Status     Count
------     -----
Ersatzwert   158
Gestoert     112
OK         51537
```

In der ersten Fassung steht in `ProcessId` viermal dieselbe Nummer: die Ihrer Sitzung, also der Wert von `$PID`. Die drei Zahlen der Zählung ergeben zusammen 51807.

```powershell
$servers | Get-ImportServiceOverview
```

```text
ComputerName Status QueueLength ResponseMs
------------ ------ ----------- ----------
IMP-NORD-01  Bereit          34        700
IMP-NORD-02  Bereit           5        800
DB-NORD-01   Gesto…           5        800
<Fehlermeldung: WEB-NORD-01 antwortet nicht (Zeitlimit: 2 s).>
IMP-SUED-01  Bereit          19       1200
IMP-SUED-02  Bereit          30        300
DB-SUED-01   Bereit          37       1000
WEB-SUED-01  Bereit          29       1200
IMP-WEST-01  Bereit          12        500
<Fehlermeldung: IMP-WEST-02 antwortet nicht (Zeitlimit: 2 s).>
DB-WEST-01   Bereit           6        900
WEB-WEST-01  Bereit          22        500
IMP-OST-01   Gesto…           1        400
IMP-OST-02   Bereit          11        400
DB-OST-01    Bereit          33        600
WEB-OST-01   Bereit          30        300
```

14 Zeilen und zwei Fehlermeldungen. Der Status `Gestoert` ist in dieser Ausgabe abgeschnitten: PowerShell legt die Spaltenbreite fest, sobald die erste Zeile da ist, und wartet nicht auf die übrigen.

## Selbstkontrolle: Zählung nach jeder Aufgabe

```powershell
Invoke-Pester .\tests -ExcludeTagFilter Zusatz -Output Detailed   # alle Aufgaben
Invoke-Pester .\tests -Output Detailed                            # alle Aufgaben und die Zusatzaufgabe
```

| Stand | ohne Zusatzaufgabe: `Tests Passed` | `Failed` | mit Zusatzaufgabe: `Tests Passed` | `Failed` | Aufgabe 1 | Aufgabe 2 | Aufgabe 3 | Zusatzaufgabe |
|---|---|---|---|---|---|---|---|---|
| vor der ersten Aufgabe | 4 | 23 | 4 | 26 | 2 von 12 | 1 von 9 | 1 von 6 | 0 von 3 |
| nach Aufgabe 1 | 14 | 13 | 14 | 16 | 12 von 12 | 1 von 9 | 1 von 6 | 0 von 3 |
| nach Aufgabe 2 | 22 | 5 | 22 | 8 | 12 von 12 | 9 von 9 | 1 von 6 | 0 von 3 |
| nach Aufgabe 3 | 27 | 0 | 27 | 3 | 12 von 12 | 9 von 9 | 6 von 6 | 0 von 3 |
| mit Zusatzaufgabe | 27 | 0 | 30 | 0 | 12 von 12 | 9 von 9 | 6 von 6 | 3 von 3 |

Die Zählung gilt, wenn Sie die Aufgaben in dieser Reihenfolge lösen. Fertig ist eine Aufgabe erst, wenn ihr Block vollständig aus `[+]` besteht. Für Aufgabe 4 gibt es keinen Test.

Ohne die Zusatzaufgabe nennt die letzte Zeile zusätzlich `NotRun: 3`: Das sind die drei Tests mit dem Tag `Zusatz`.

Die einzelnen Dateien: `Aufgabe1-Standorte.Tests.ps1` hat 12 Tests, `Aufgabe2-Ziele.Tests.ps1` 12 (9 zu Aufgabe 2, 3 zur Zusatzaufgabe), `Aufgabe3-Zaehlung.Tests.ps1` 6. Ein Lauf aller Tests dauert 15 bis 20 Sekunden, weil die Tests Jobs starten und `Get-ImportServiceStatus` wirklich wartet.

## Nach Aufgabe 1

```powershell
$files | Get-SiteSummary -UseJob | Format-Table
```

```text
Site FileCount RowCount InvalidCount          Sum ProcessId
---- --------- -------- ------------          --- ---------
Nord         9    12953           75 10636790,830    <PID 1>
Ost          9    12953           78 10333508,900    <PID 2>
Sued         9    12948           78  8668794,810    <PID 3>
West         9    12953           75 10956605,220    <PID 4>
```

Dieselben Zahlen wie ohne `-UseJob`. In `ProcessId` stehen vier verschiedene Nummern, keine davon ist `$PID`. Die Reihenfolge der vier Zeilen darf bei Ihnen eine andere sein.

Die Störung aus dem README:

```powershell
Get-SiteSummary -Path .\arbeit\stoerung\*.csv -UseJob | Format-Table
Get-Job
```

```text
<Fehlermeldung: Standort West: Auswertung gescheitert. West_2026-11-23.csv, Zeile 1440: Zeitstempel oder Wert nicht lesbar. …>

Site FileCount RowCount InvalidCount         Sum ProcessId
---- --------- -------- ------------         --- ---------
Nord         1     1440            8 1181440,190    <PID 1>
Ost          1     1439           10 1147398,180    <PID 2>
Sued         1     1438            7  964292,340    <PID 3>
```

Drei Zeilen und eine Fehlermeldung für West, mit und ohne `-UseJob`. `Get-Job` gibt danach nichts aus. Der Wortlaut hinter dem Doppelpunkt darf bei Ihnen anders sein, der Fehler trägt `West` als `TargetObject`:

```powershell
try {
    Get-SiteSummary -Path .\arbeit\stoerung\*.csv -UseJob -ErrorAction Stop
}
catch {
    "TargetObject: $($_.TargetObject)"
}
```

```text
TargetObject: West
```

## Nach Aufgabe 2

```powershell
$servers | Get-ImportServiceOverview | Format-Table
```

```text
ComputerName Status        QueueLength ResponseMs
------------ ------        ----------- ----------
IMP-NORD-01  Bereit                 34        700
IMP-NORD-02  Bereit                  5        800
DB-NORD-01   Gestoert                5        800
WEB-NORD-01  Keine Antwort
IMP-SUED-01  Bereit                 19       1200
IMP-SUED-02  Bereit                 30        300
DB-SUED-01   Bereit                 37       1000
WEB-SUED-01  Bereit                 29       1200
IMP-WEST-01  Bereit                 12        500
IMP-WEST-02  Keine Antwort
DB-WEST-01   Bereit                  6        900
WEB-WEST-01  Bereit                 22        500
IMP-OST-01   Gestoert                1        400
IMP-OST-02   Bereit                 11        400
DB-OST-01    Bereit                 33        600
WEB-OST-01   Bereit                 30        300
```

16 Zeilen in der Reihenfolge der Serverliste, keine Fehlermeldung: 12 Server sind `Bereit`, 2 `Gestoert`, 2 geben `Keine Antwort`. Die Tabelle erscheint am Stück.

Ihre drei Schätzungen und Messwerte für `-ThrottleLimit 2`, `5` und `16` vergleichen wir in der Nachbesprechung.

## Nach Aufgabe 3

```powershell
$files | Get-StatusCount -ThrottleLimit 4
```

```text
Status     Count
------     -----
Ersatzwert   158
Gestoert     112
OK         51537
```

Dieselben drei Zeilen wie ohne `-ThrottleLimit`.

## Aufgabe 4

```powershell
.\Measure-Evaluation.ps1 | Format-Table -AutoSize
```

```text
Command                          Files FirstSeconds SecondSeconds Note
-------                          ----- ------------ ------------- ----
Get-SiteSummary                     36          ...           ...
Get-SiteSummary -UseJob             36          ...           ...
Get-StatusCount                     36          ...           ...
Get-StatusCount -ThrottleLimit 4    36          ...           ...
```

Vier Zeilen, mit `-Repeat 4` steht in `Files` 144, mit `-ThrottleLimit 2` oder `8` nennt die letzte Zeile diesen Wert. Die Spalte `Note` ist leer. Die Sekunden sind Ihre eigenen: Vorlage zum Übertragen in Ihre Notizen. Alle Werte in Sekunden.

**Messung mit 36 Dateien.** Lauf 1 und Lauf 4 ohne Parameter, Lauf 2 mit `-ThrottleLimit 2`, Lauf 3 mit `-ThrottleLimit 8`.

| Aufruf | erster Aufruf: Lauf 1 | Lauf 2 | Lauf 3 | Lauf 4 | zweiter Aufruf: Lauf 1 | Lauf 2 | Lauf 3 | Lauf 4 |
|---|---|---|---|---|---|---|---|---|
| `Get-SiteSummary` | | | | | | | | |
| `Get-SiteSummary -UseJob` | | | | | | | | |
| `Get-StatusCount` | | | | | | | | |
| `Get-StatusCount -ThrottleLimit` mit 4, 2, 8 und 4 | | | | | | | | |

In den ersten drei Zeilen stehen je Zelle vier Messungen desselben Aufrufs: Ihr Abstand ist die Streuung Ihres Rechners. In der letzten Zeile gehören Lauf 1 und Lauf 4 zu `-ThrottleLimit 4`, Lauf 2 und Lauf 3 je zu einem anderen Wert.

**Messung mit 144 Dateien** (`-Repeat 4`), Lauf 5 und Lauf 6.

| Aufruf | erster Aufruf: Lauf 5 | Lauf 6 | zweiter Aufruf: Lauf 5 | Lauf 6 |
|---|---|---|---|---|
| `Get-SiteSummary` | | | | |
| `Get-SiteSummary -UseJob` | | | | |
| `Get-StatusCount` | | | | |
| `Get-StatusCount -ThrottleLimit 4` | | | | |

Je Zelle zwei Messungen desselben Aufrufs: Ihr Abstand ist die Streuung bei 144 Dateien.

**Berechnung,** mit der Dauer des ersten Aufrufs. Spalte A und B: je Zelle der kleinste Wert, bei `-ThrottleLimit 4` in Spalte A der kleinere aus Lauf 1 und Lauf 4.

| Fassung | A: Dauer bei 36 Dateien | B: Dauer bei 144 Dateien | C: Sekunden je weiterer Datei, (B minus A) geteilt durch 108 | D: fester Anteil, A minus 36 mal C | E: Dauer für 1460 Dateien, D plus 1460 mal C |
|---|---|---|---|---|---|
| `Get-SiteSummary` | | | | | |
| `Get-SiteSummary -UseJob` | | | | | |
| `Get-StatusCount` | | | | | |
| `Get-StatusCount -ThrottleLimit 4` | | | | | |

Spalte E vergrößert jede Streuung: Liegen Ihre beiden Läufe mit 144 Dateien um 0,5 Sekunden auseinander, ist E nur auf rund 7 Sekunden genau. Ein Unterschied zwischen zwei Fassungen in Spalte E zählt erst, wenn er größer ist.

**Ab wie vielen Dateien lohnt die verteilte Fassung?** Je Paar eine Grenze: (D der verteilten Fassung minus D der Schleife) geteilt durch (C der Schleife minus C der verteilten Fassung).

- Oberhalb der Grenze gewinnt die Fassung mit dem kleineren C, unterhalb die andere. Liegt die Grenze unter null, gewinnt die Fassung mit dem kleineren C bei jeder Menge.
- Wächst die Dauer von 36 auf 144 Dateien bei beiden Fassungen um gleich viel, also mit einem Unterschied innerhalb der Streuung Ihrer Läufe mit 144 Dateien, gibt es keine Grenze: Dann bleibt bei jeder Menge der Abstand, den die beiden Werte in Spalte D haben.

| Paar | Grenze in Dateien | Die verteilte Fassung lohnt |
|---|---|---|
| `Get-SiteSummary -UseJob` gegen `Get-SiteSummary` | | |
| `Get-StatusCount -ThrottleLimit 4` gegen `Get-StatusCount` | | |

**Entscheidung,** je Befehl und Einsatz eine Zeile.

| Befehl | Einsatz | Fassung | Zahl aus der Berechnung, die dafür spricht |
|---|---|---|---|
| `Get-SiteSummary` | nächtlicher Lauf, 36 Dateien | | |
| `Get-SiteSummary` | Jahresauswertung, 1460 Dateien | | |
| `Get-StatusCount` | nächtlicher Lauf, 36 Dateien | | |
| `Get-StatusCount` | Jahresauswertung, 1460 Dateien | | |

Dazu Ihre zwei geschätzten Faktoren. Die Werte in Spalte E sind hochgerechnet, nicht gemessen.

## Mit Zusatzaufgabe

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Import-Module .\start\MeasurementTools; Import-Csv .\daten\server.csv -Delimiter ';' | Get-ImportServiceOverview | Format-Table"
```

Dieselbe Tabelle mit 16 Zeilen wie nach Aufgabe 2, jetzt aus Windows PowerShell 5.1.
