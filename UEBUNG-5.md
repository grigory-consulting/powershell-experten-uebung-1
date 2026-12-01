# Übung 5: Viele Dateien, viele Ziele

Das Modul `MeasurementTools` liest Messwertdateien ein, prüft die Werte und fasst sie je Gerät zusammen. Drei Befehle sind neu, jeder in einer ersten Fassung: `Get-SiteSummary` wertet den Bestand je Standort aus, `Get-StatusCount` zählt die Messwerte je Status, und `Get-ImportServiceOverview` fragt den Importdienst auf allen Servern ab. Alle drei arbeiten ihre Dateien und Server nacheinander ab. In dieser Übung verteilen Sie die Arbeit auf Prozesse und Threads und messen danach, was es gebracht hat.

Die Server der Kursdaten sind erfunden. `Get-ImportServiceStatus`, der Befehl hinter der Übersicht, fragt deshalb nichts ab: Er wartet je Server eine feste Zeit zwischen 0,3 und 1,2 Sekunden und liefert einen festen Stand. Die Übung braucht kein Netz.

## Ziel

Am Ende können die drei Befehle ihre Arbeit verteilen, und Sie wissen aus eigener Messung, wann sich das lohnt:

| Befehl | Neu |
|---|---|
| `Get-SiteSummary -UseJob` | wertet jeden Standort in einem eigenen Prozess aus |
| `Get-ImportServiceOverview -ThrottleLimit <n>` | fragt bis zu n Server gleichzeitig ab und liefert je Server genau eine Zeile |
| `Get-StatusCount -ThrottleLimit <n>` | verteilt die Dateien auf n Threads |

In Aufgabe 4 messen Sie die Schleife gegen die verteilten Fassungen und entscheiden, welche Fassung Sie wofür einsetzen.

## Voraussetzungen

- Windows mit PowerShell 7.6, VS Code mit der PowerShell-Erweiterung, Pester 5.
- Keine Adminrechte, kein Netz.
- Aufgabe 2 und Aufgabe 3 brauchen PowerShell 7: `ForEach-Object -Parallel` gibt es in Windows PowerShell 5.1 nicht, und `Start-ThreadJob` gehört dort nicht zum Lieferumfang. Aufgabe 1 läuft in beiden Versionen. Die Zusatzaufgabe zeigt für Aufgabe 2 einen Weg, der in beiden läuft.
- Alle Befehle unten laufen im Ordner des Repositorys, also dort, wo diese Datei liegt.

## Was im Ordner liegt

| Pfad | Inhalt |
|---|---|
| `New-CourseData.ps1` | erzeugt die Übungsdaten unter `daten\` |
| `start\MeasurementTools\` | das Modul: die drei bekannten Befehle, `Get-ImportServiceStatus` und die drei neuen Befehle in erster Fassung. Hier arbeiten Sie. |
| `start\MeasurementTools\Public\Get-SiteSummary.ps1` | Aufgabe 1 |
| `start\MeasurementTools\Public\Get-ImportServiceOverview.ps1` | Aufgabe 2 und Zusatzaufgabe |
| `start\MeasurementTools\Public\Get-StatusCount.ps1` | Aufgabe 3 |
| `Measure-Evaluation.ps1` | Messwerkzeug für Aufgabe 4 |
| `tests\` | Selbstkontrolle, eine Datei je Aufgabe |
| `EXPECTED_RESULTS.md` | erwartete Ausgaben zum Vergleichen |

Die Musterlösung kommt nach der Übung ins Kursprojekt.

Das Modul im Startstand hat die Version 0.1.0 und baut auf dem Stand nach Übung 1 auf. Die Erweiterungen aus den Übungen 3 und 4 (die Klasse `Measurement`, `Get-ImportLogEntry`, `Copy-MeasurementArchive`) braucht diese Übung nicht, deshalb fehlen sie. `Get-ImportServiceStatus` ist fertig: An dieser Datei ändern Sie nichts.

## Vorbereitung

**1. Den Startstand holen**

Committen Sie zuerst Ihren eigenen Stand. Dann holen Sie den Branch mit dem Startstand dieser Übung und legen darauf Ihren Arbeitsbranch an:

```powershell
git fetch origin
git switch -c feature/parallel origin/parallel
```

Ihr Stand aus den Übungen 1 bis 4 bleibt auf seinem Branch erhalten.

Fehlt `daten\`, oder ist der Ordner unvollständig, erzeugen Sie die Daten neu: `.\New-CourseData.ps1 -Force`. Das Skript legt unter `daten\` 36 Messwertdateien, neun Logdateien des Importdienstes und eine Serverliste mit 16 Namen an.

**2. Die Ausgangslage ansehen**

```powershell
Import-Module .\start\MeasurementTools -Force
Get-Command -Module MeasurementTools

$files = Get-ChildItem .\daten\messwerte\*.csv
$servers = Import-Csv .\daten\server.csv -Delimiter ';'

$files | Get-SiteSummary | Format-Table
$files | Get-StatusCount
$servers | Get-ImportServiceOverview
```

Sie sehen sieben Befehle, vier Zeilen für die Standorte, drei Zeilen für die Status und danach die Übersicht über die Server. Die Zeilen der Übersicht erscheinen einzeln, dazwischen stehen zwei Fehlermeldungen: Zwei Server antworten nicht. Lesen Sie die drei Dateien unter `start\MeasurementTools\Public`, an denen Sie arbeiten werden, und die Hilfe von `Get-ImportServiceStatus`.

Laden Sie das Modul nach jeder Änderung mit `-Force` neu. Die Selbstkontrolle lädt es bei jedem Lauf selbst neu.

**3. Die Selbstkontrolle starten**

```powershell
Invoke-Pester .\tests\Aufgabe1-Standorte.Tests.ps1 -Output Detailed                        # Aufgabe 1
Invoke-Pester .\tests\Aufgabe2-Ziele.Tests.ps1 -ExcludeTagFilter Zusatz -Output Detailed   # Aufgabe 2
Invoke-Pester .\tests\Aufgabe3-Zaehlung.Tests.ps1 -Output Detailed                         # Aufgabe 3
Invoke-Pester .\tests -ExcludeTagFilter Zusatz -Output Detailed                            # alle Aufgaben
Invoke-Pester .\tests -Output Detailed                                                     # alle Aufgaben und die Zusatzaufgabe
```

Vor der ersten Aufgabe meldet der Lauf über alle Aufgaben in der letzten Zeile `Tests Passed: 4, Failed: 23`. Vier Tests sind schon grün: Sie halten fest, was die erste Fassung richtig macht und was so bleiben soll. Die Zählung nach jeder Aufgabe steht in `EXPECTED_RESULTS.md`. Für Aufgabe 4 gibt es keinen Test: Ihr Ergebnis dort ist eine Tabelle mit Messwerten und eine Entscheidung.

Die Tests legen ihre Prüfdateien bei jedem Lauf selbst an und brauchen die Kursdaten nicht. Die drei Tests zur Zusatzaufgabe starten Windows PowerShell 5.1 und tragen das Tag `Zusatz`. Mit `-ExcludeTagFilter Zusatz` bleiben sie weg, bis Sie die Zusatzaufgabe angehen. Laufen sie mit, meldet der Lauf vor der ersten Aufgabe `Tests Passed: 4, Failed: 26`.

## Aufgabe 1: Standorte in eigenen Prozessen auswerten

Die Auswertung je Standort läuft nachts, ein Standort nach dem anderen. Künftig soll jeder Standort seinen eigenen Prozess bekommen. Dann laufen die vier Standorte gleichzeitig, und ein Standort, dessen Auswertung aus dem Ruder läuft, reißt die anderen nicht mit.

**Erst ansehen.** Was steht in `ProcessId`, und was liefert `$PID`?

```powershell
$files | Get-SiteSummary | Format-Table
$PID
```

**Ziel.** `Get-SiteSummary` bekommt den Schalter `-UseJob`. Mit dem Schalter wertet für jeden Standort ein eigener Prozess aus, alle gleichzeitig. Für den Aufrufer ändert sich sonst nichts:

- Je Standort kommt ein Objekt mit genau den sechs Eigenschaften der ersten Fassung und denselben Zahlen. In `ProcessId` steht der Prozess, der gearbeitet hat.
- Scheitert die Auswertung eines Standorts, gilt weiter die Regel der ersten Fassung: kein Objekt für diesen Standort, ein Fehler im Fehlerstrom mit dem Standort als `TargetObject`, und die übrigen Standorte kommen trotzdem. Ein Skript, das den Befehl mit `-ErrorAction Stop` aufruft, fängt den Fehler mit `try` und `catch`.
- Nach dem Aufruf steht kein Job mehr in der Sitzung, auch nicht nach einem Fehler.

Ohne `-UseJob` bleibt der Befehl, wie er ist.

**Bausteine.** `Start-Job`, `-ArgumentList` oder `$using:`, `Wait-Job`, `Receive-Job`, `Remove-Job`, `try` und `finally`. Sehen Sie am Jobobjekt nach: Was steht in `State`, wenn die Auswertung eines Standorts scheitert?

**Entscheiden Sie:** Was gibt ein Job an die Sitzung zurück: die Messwerte, die Zusammenfassung je Gerät oder die fertige Zeile für den Standort?

**Prüfen.** Für eine Störung zum Ausprobieren kopieren Sie die vier Dateien eines Tages und hängen an die Datei von West eine Zeile mit einem unlesbaren Wert an:

```powershell
$null = New-Item .\arbeit\stoerung -ItemType Directory -Force
Copy-Item .\daten\messwerte\*_2026-11-23.csv .\arbeit\stoerung
Add-Content .\arbeit\stoerung\West_2026-11-23.csv '23.11.2026 23:59;G-1042;kaputt;kWh;OK'

$files | Get-SiteSummary -UseJob | Format-Table
Get-SiteSummary -Path .\arbeit\stoerung\*.csv -UseJob | Format-Table
Get-Job
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Rufen Sie Ihre Fassung von Hand auf und lesen Sie die rote Meldung genau: Meldet sich die Sitzung oder ein Job? `01-jobs.ps1` aus der Vorführung hat gezeigt, was ein Job ist. Was weiß er von Ihrer Sitzung?

Stimmt `FileCount` nicht, lassen Sie den Job ausgeben, was in seinem Parameter ankommt.

Bleiben Jobs zurück, sehen Sie mit `Get-Job` nach, in welchem Zustand sie sind. Suchen Sie dann die Zeile Ihres Codes, die nach einem Fehler nicht mehr läuft.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

Eine Funktion des Moduls findet den Ordner des Moduls über `$MyInvocation.MyCommand.Module.ModuleBase`. `-ArgumentList $ordner, $dateien` übergibt zwei Argumente. Ein einzelnes Array als `-ArgumentList` verteilt PowerShell dagegen auf die Parameter des Skriptblocks: Jedes Element wird ein eigenes Argument.

Im Job kann derselbe Befehl laufen, ohne `-UseJob` und nur für die Dateien eines Standorts. `Select-Object` mit einer Liste von Eigenschaften lässt weg, was nicht dazugehört. `finally` läuft auch dann, wenn ein Fehler den Aufruf beendet.

</details>

## Aufgabe 2: Viele Ziele auf einmal abfragen

Das Team sieht jeden Morgen nach, ob der Importdienst auf allen Servern bereit ist. Die Übersicht braucht dafür zu lange, und für zwei Server fehlt die Zeile ganz.

**Erst messen.** Wie lange braucht die erste Fassung für die 16 Server?

```powershell
Measure-Command { $servers | Get-ImportServiceOverview -ErrorAction SilentlyContinue } | Select-Object TotalSeconds
```

**Ziel.** `Get-ImportServiceOverview` fragt die Server gleichzeitig ab und bekommt dafür den Parameter `-ThrottleLimit`. Er legt fest, wie viele Abfragen höchstens gleichzeitig laufen.

- Je Server kommt genau ein Objekt, in der Reihenfolge der Eingabe und mit genau den vier Eigenschaften der ersten Fassung.
- Ein Server, der nicht antwortet, ist ein Ergebnis und kein Fehler des Aufrufs: Er steht mit dem Status `Keine Antwort` in der Übersicht, `QueueLength` und `ResponseMs` sind leer (`$null`). Der Aufruf schreibt für ihn keinen Fehler.
- Alle anderen Server stehen mit dem Stand da, den `Get-ImportServiceStatus` meldet.

**Bausteine.** `ForEach-Object -Parallel` oder `Start-ThreadJob`, dazu `02-threads.ps1` aus der Vorführung, `try` und `catch`.

**Erst schätzen, dann messen.** Sobald Ihre Fassung läuft: Wie lange braucht sie für die 16 Server mit `-ThrottleLimit 2`, mit `5` und mit `16`? Notieren Sie drei Zahlen, bevor Sie messen.

```powershell
foreach ($limit in 2, 5, 16) {
    $seconds = (Measure-Command { $servers | Get-ImportServiceOverview -ThrottleLimit $limit }).TotalSeconds
    '{0,2}: {1:N1} s' -f $limit, $seconds
}
```

**Entscheiden Sie:** Welchen Standardwert bekommt `-ThrottleLimit`, und was begrenzt die Zahl bei dieser Arbeit? Gilt Ihre Begründung auch für 500 Server?

**Prüfen.**

```powershell
$servers | Get-ImportServiceOverview | Format-Table
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Haben alle 16 Server denselben Status, und das schon nach einem Bruchteil einer Sekunde? Dann lassen Sie sich im `catch` die Meldung des Fehlers ausgeben, bevor Sie ihn in ein Ergebnis verwandeln. Dazu passt der Teil von `02-threads.ps1`, der zeigt, was ein paralleler Block von der Sitzung sieht.

Stimmt die Reihenfolge nicht, sehen Sie sich den Teil von `02-threads.ps1` zur Reihenfolge der Ergebnisse an. Was muss jedes Ergebnis mitbringen, damit die Sitzung es wieder einordnen kann?

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

`Get-ImportServiceStatus` meldet das Zeitlimit als Fehler mit einer Ausnahme vom Typ `System.TimeoutException`. `-ErrorAction Stop` am Aufruf macht daraus einen Fehler, den `catch` sieht, und `catch [System.TimeoutException]` fängt nur diesen.

Geben Sie jedem Server eine laufende Nummer mit in den Block, und lassen Sie sie mit dem Ergebnis wieder herauskommen. `Sort-Object` ordnet danach, `Select-Object` lässt die Nummer am Ende weg.

</details>

## Aufgabe 3: Zählen auf mehreren Threads

`Get-StatusCount` zählt über alle Dateien, wie oft jeder Status vorkommt. Auch diese Arbeit soll sich verteilen lassen.

**Ziel.** `Get-StatusCount` bekommt den Parameter `-ThrottleLimit`. Mit dem Parameter verteilt der Befehl die Dateien auf so viele Threads. Die Ausgabe bleibt dieselbe wie ohne den Parameter: je Status ein Objekt mit `Status` und `Count` als ganzer Zahl, sortiert nach dem Status, mit denselben Zahlen. Ohne `-ThrottleLimit` arbeitet der Befehl weiter in einer Schleife.

**Bausteine.** `ForEach-Object -Parallel`, dazu `02-threads.ps1` und `03-gemeinsame-daten.ps1` aus der Vorführung.

**Entscheiden Sie:** Zählen alle Threads in eine gemeinsame Sammlung, oder gibt jeder Thread sein Teilergebnis zurück, und die Sitzung zählt zusammen? Beide Wege lassen sich richtig bauen.

**Prüfen.** Rufen Sie den Befehl mit und ohne `-ThrottleLimit` auf:

```powershell
$files | Get-StatusCount -ThrottleLimit 4
$files | Get-StatusCount
```

<details>
<summary>Hinweis 1: die Richtung</summary>

Rufen Sie Ihre Fassung fünfmal hintereinander auf und vergleichen Sie die Zeilen miteinander und mit dem Aufruf ohne `-ThrottleLimit`:

```powershell
1..5 | ForEach-Object {
    ($files | Get-StatusCount -ThrottleLimit 4 | ForEach-Object { '{0}={1}' -f $_.Status, $_.Count }) -join '  '
}
```

Dazu passt `03-gemeinsame-daten.ps1` aus der Vorführung.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

Ein paralleler Block kann eine Hashtable zurückgeben: Sie kommt in der Sitzung als ein Objekt an, je Datei eine.

Wer bei einer gemeinsamen Sammlung bleibt, braucht eine Operation, die Lesen, Erhöhen und Schreiben in einem Schritt erledigt, oder eine Sperre um die drei Schritte: `AddOrUpdate()` eines `ConcurrentDictionary` oder `[System.Threading.Monitor]::Enter()` und `Exit()`.

</details>

## Aufgabe 4: Messen und entscheiden

Zwei Einsätze stehen an. Der nächtliche Lauf wertet die 36 Dateien eines Bestands aus, als Skript, das jede Nacht neu startet. Die Jahresauswertung arbeitet mit 1460 Dateien: vier Standorte, 365 Tage. Für beide Einsätze entscheiden Sie je Befehl, welche Fassung läuft: die Schleife oder die verteilte.

Das Messwerkzeug `Measure-Evaluation.ps1` nimmt Ihnen das Stoppen ab. Es misst vier Aufrufe Ihres Moduls unter `start\`, alle mit denselben Dateien: `Get-SiteSummary`, `Get-SiteSummary -UseJob`, `Get-StatusCount` und `Get-StatusCount -ThrottleLimit 4`. Für jeden Aufruf startet es eine neue PowerShell, lädt das Modul und führt den Aufruf zweimal hintereinander aus. Die Tabelle nennt die Dauer des ersten und des zweiten Aufrufs. Gemessen wird nur der Aufruf, nicht der Start der PowerShell.

Fehlt Ihrem Modul noch Aufgabe 1 oder Aufgabe 3, messen Sie mit dem fertigen Modul aus dem Kursprojekt: Holen Sie es mit `git -C $HOME\Kurs\trainer pull`, und hängen Sie an jeden Aufruf des Messwerkzeugs `-ModuleRoot $HOME\Kurs\trainer\fertig\MeasurementTools` an.

Die vier Aufrufe sind zwei Paare aus Schleife und verteilter Fassung, und die Paare tun Verschiedenes: `Get-SiteSummary` liest, prüft und fasst zusammen, `Get-StatusCount` liest und zählt. Vergleichen Sie jede verteilte Fassung nur mit ihrer eigenen Schleife.

**Erst schätzen.** Notieren Sie zwei Faktoren für die 36 Dateien, bevor Sie messen:

- Um welchen Faktor ist `Get-SiteSummary -UseJob` schneller oder langsamer als `Get-SiteSummary`?
- Um welchen Faktor ist `Get-StatusCount -ThrottleLimit 4` schneller oder langsamer als `Get-StatusCount`?

**Dann messen.** Sechs Läufe. Jede Tabelle erscheint, sobald ihre vier Aufrufe gemessen sind.

```powershell
.\Measure-Evaluation.ps1 | Format-Table -AutoSize
.\Measure-Evaluation.ps1 -ThrottleLimit 2 | Format-Table -AutoSize
.\Measure-Evaluation.ps1 -ThrottleLimit 8 | Format-Table -AutoSize
.\Measure-Evaluation.ps1 | Format-Table -AutoSize
.\Measure-Evaluation.ps1 -Repeat 4 | Format-Table -AutoSize
.\Measure-Evaluation.ps1 -Repeat 4 | Format-Table -AutoSize
```

Die ersten vier Läufe messen die 36 Dateien, und zwischen ihnen ändert sich nur der Aufruf mit `-ThrottleLimit`. Die drei anderen Aufrufe haben Sie danach viermal gemessen, den mit `-ThrottleLimit 4` zweimal (Lauf 1 und Lauf 4). Mit `-Repeat 4` gehen dieselben 36 Dateien viermal hintereinander in jeden Aufruf, als Ersatz für 144 Dateien. Diesen Lauf starten Sie zweimal. Tragen Sie alle Werte in die Vorlage in `EXPECTED_RESULTS.md` ein und beantworten Sie für sich:

1. Wie weit liegen die vier Werte derselben Zelle bei 36 Dateien auseinander, wie weit die zwei bei 144 Dateien? Ein Unterschied zwischen zwei Fassungen zählt erst, wenn er größer ist.
2. Bei welchen Aufrufen liegen bei 36 Dateien erster und zweiter Aufruf weit auseinander, bei welchen nicht? Was heißt das für ein Skript, das jede Nacht neu startet?
3. Was ändert sich mit `-ThrottleLimit 2` und mit `-ThrottleLimit 8`?

**Dann berechnen.** Je Fassung zwei Zahlen aus der Dauer des ersten Aufrufs. Nehmen Sie je Zelle den kleinsten Wert: Was nebenher läuft, macht eine Messung langsamer, nicht schneller.

- Sekunden je weiterer Datei: der Unterschied der Dauer zwischen 144 und 36 Dateien, geteilt durch 108.
- Fester Anteil, der nicht von der Menge abhängt: die Dauer bei 36 Dateien minus 36 mal die Sekunden je weiterer Datei.

Daraus je Paar: Ab wie vielen Dateien lohnt sich die verteilte Fassung auf Ihrem Rechner? Und wie lange dauert die Jahresauswertung mit jeder Fassung, also der feste Anteil plus 1460 mal die Sekunden je weiterer Datei? Die Vorlage führt Schritt für Schritt durch die Berechnung. Die Dauer für 1460 Dateien ist hochgerechnet, nicht gemessen.

**Entscheiden Sie:** je Befehl und Einsatz eine Zeile mit der Fassung und der Zahl aus Ihrer Berechnung, die dafür spricht. Beim nächtlichen Lauf stehen nur wenige Sekunden auf dem Spiel: Dort darf die einfachere Fassung gewinnen. Die Tabellen der Gruppe tragen wir in der Nachbesprechung zusammen.

<details>
<summary>Hinweis 1: die Richtung</summary>

Ihre Zahlen weichen von denen am Nachbartisch ab? Vergleichen Sie zuerst die Rechner: `[Environment]::ProcessorCount` nennt die Zahl der logischen Kerne. Vergleichen Sie Zeilen nur innerhalb einer Tabelle, die auf einem Rechner entstanden ist.

Springen die Zahlen von Lauf zu Lauf, schließen Sie andere Programme und messen Sie ein zweites Mal.

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

Meldet das Messwerkzeug in der Spalte `Note` einen Parameter, den es nicht gibt, fehlt Ihrem Modul noch Aufgabe 1 oder Aufgabe 3. Die beiden Zeilen ohne `-UseJob` und ohne `-ThrottleLimit` misst es trotzdem.

Ist `-UseJob` bei Ihnen langsamer als die Schleife? Prüfen Sie, ob Ihr Befehl erst alle Jobs startet und dann einsammelt, oder ob er nach jedem Start wartet.

</details>

## Zusatzaufgabe: Die Übersicht läuft auch unter Windows PowerShell 5.1

Auf einigen Servern gibt es nur Windows PowerShell 5.1. Dort kennt `ForEach-Object` kein `-Parallel`, und `Start-ThreadJob` ist nicht installiert.

**Ziel.** `Get-ImportServiceOverview` liefert unter Windows PowerShell 5.1 dasselbe wie unter PowerShell 7, ohne dass dort etwas installiert wird: je Server eine Zeile in der Reihenfolge der Eingabe, `Keine Antwort` für Server, die nicht antworten, und die Abfragen laufen gleichzeitig.

**Bausteine.** `04-runspacepool.ps1` aus der Vorführung: `[runspacefactory]::CreateRunspacePool()`, `[powershell]::Create()`, `AddCommand()` oder `AddScript()`, `BeginInvoke()`, `EndInvoke()`, `Streams.Error`, `Dispose()` und ein `InitialSessionState` mit dem Modul.

**Prüfen.**

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Import-Module .\start\MeasurementTools; Import-Csv .\daten\server.csv -Delimiter ';' | Get-ImportServiceOverview | Format-Table"
```

Die Selbstkontrolle für diese Aufgabe läuft ohne `-ExcludeTagFilter`: `Invoke-Pester .\tests\Aufgabe2-Ziele.Tests.ps1 -Output Detailed`.

<details>
<summary>Hinweis 1: die Richtung</summary>

In welcher Reihenfolge sammeln Sie die Aufträge ein? Und wo steht nach `EndInvoke()` ein Fehler, der den Auftrag nicht abgebrochen hat?

</details>

<details>
<summary>Hinweis 2: die Bausteine</summary>

Legen Sie je Server ein eigenes `[powershell]`-Objekt an, mit `AddCommand('Get-ImportServiceStatus')` und `AddParameter()`. `Streams.Error` enthält die Fehler eines Auftrags, an `Exception` erkennen Sie das Zeitlimit. Den Ordner des Moduls bekommt der Pool über `ImportPSModule()` am `InitialSessionState`.

</details>

## Wenn etwas hakt

- **Eine Änderung wirkt nicht:** Speichern Sie die Datei und laden Sie das Modul mit `Import-Module .\start\MeasurementTools -Force` neu.
- **In der Sitzung stehen Jobs herum:** `Get-Job` zeigt sie, `Get-Job | Remove-Job -Force` entfernt sie.
- **Ein Aufruf oder eine Messung kommt nicht zurück:** Brechen Sie mit <kbd>Strg</kbd>+<kbd>C</kbd> ab, sehen Sie mit `Get-Job` nach, was noch läuft, und wiederholen Sie den Aufruf.
- **Ein einzelner Test mit einer Zeitangabe im Namen ist rot:** Wiederholen Sie den Lauf einmal. Diese Tests messen eine Dauer.
- **Ein Messwert fällt völlig aus der Reihe:** Wiederholen Sie die Messung und notieren Sie beide Werte.
- **Die Daten sind verändert oder unvollständig:** `.\New-CourseData.ps1 -Force` erzeugt sie neu.
- **Der Ordner `arbeit` soll weg:** `Remove-Item .\arbeit -Recurse -Force`. Er gehört nur zu dieser Übung.
