<#
    Selbstkontrolle für Übung 5, Aufgabe 2 und Zusatzaufgabe.

    Start aus dem Ordner der Übung:

        Invoke-Pester .\tests\Aufgabe2-Ziele.Tests.ps1 -Output Detailed

    Geprüft wird das Modul unter start\MeasurementTools. Die Tests arbeiten
    mit den 16 Namen der Serverliste, die Datei daten\server.csv brauchen sie
    nicht. Get-ImportServiceStatus wartet wirklich: Ein Lauf dauert deshalb
    einige Sekunden.

    Die Tests zur Zusatzaufgabe starten Windows PowerShell 5.1 (powershell.exe)
    und laufen nur unter Windows. Sie tragen das Tag Zusatz. Ohne sie:

        Invoke-Pester .\tests\Aufgabe2-Ziele.Tests.ps1 -ExcludeTagFilter Zusatz -Output Detailed
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester: Variablen aus BeforeAll und BeforeDiscovery werden in den Testblöcken benutzt.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'ModuleRoot', Justification = 'Pester: Der Parameter wird in BeforeAll benutzt.')]
param(
    # Ordner des Moduls, das geprüft wird.
    [string]$ModuleRoot = (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'start') 'MeasurementTools')
)

BeforeDiscovery {
    $windowsPowerShellMissing = $null -eq (Get-Command -Name powershell.exe -CommandType Application -ErrorAction SilentlyContinue)
}

BeforeAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
    Import-Module -Name $ModuleRoot -Force

    # Die Namen aus daten\server.csv, in der Reihenfolge der Datei.
    $serverNames = @(
        'IMP-NORD-01', 'IMP-NORD-02', 'DB-NORD-01', 'WEB-NORD-01'
        'IMP-SUED-01', 'IMP-SUED-02', 'DB-SUED-01', 'WEB-SUED-01'
        'IMP-WEST-01', 'IMP-WEST-02', 'DB-WEST-01', 'WEB-WEST-01'
        'IMP-OST-01', 'IMP-OST-02', 'DB-OST-01', 'WEB-OST-01'
    )

    function Invoke-Overview {
        # Ruft Get-ImportServiceOverview auf und hält fest, was herauskommt:
        # die Objekte, die Fehler aus dem Fehlerstrom, einen Fehler, der den
        # Aufruf beendet hat, und die Dauer in Sekunden.
        param([string[]]$ComputerName, [hashtable]$Extra = @{})

        # Der Aufruf hängt nicht davon ab, was in der Sitzung als
        # $ErrorActionPreference eingestellt ist.
        $arguments = @{ ErrorAction = 'Continue' }
        foreach ($key in $Extra.Keys) {
            $arguments[$key] = $Extra[$key]
        }

        $run = [pscustomobject]@{ Output = @(); Errors = @(); Failure = $null; Seconds = 0.0 }
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            $all = @(Get-ImportServiceOverview -ComputerName $ComputerName @arguments 2>&1)
            $run.Errors = @($all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
            $run.Output = @($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
        }
        catch {
            $run.Failure = $_
        }
        $watch.Stop()
        $run.Seconds = $watch.Elapsed.TotalSeconds
        $run
    }
}

AfterAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
}

Describe 'Aufgabe 2: Viele Ziele auf einmal abfragen' {

    Context 'Zwei Ziele, die antworten' {

        BeforeAll {
            $run = Invoke-Overview -ComputerName 'IMP-SUED-02', 'WEB-OST-01'
        }

        It 'liefert je Ziel ComputerName, Status, QueueLength und ResponseMs' {
            $run.Failure | Should -BeNullOrEmpty
            $run.Output.Count | Should -Be 2
            $south = $run.Output | Where-Object { $_.ComputerName -eq 'IMP-SUED-02' }
            $south | Should -Not -BeNullOrEmpty
            $south.Status | Should -Be 'Bereit'
            $south.QueueLength | Should -Be 30
            $south.ResponseMs | Should -Be 300
        }
    }

    Context 'Alle 16 Ziele der Serverliste mit -ThrottleLimit 16' {

        BeforeAll {
            $run = Invoke-Overview -ComputerName $serverNames -Extra @{ ThrottleLimit = 16 }
        }

        It 'liefert je Ziel genau ein Objekt' {
            $run.Failure | Should -BeNullOrEmpty
            $run.Output.Count | Should -Be 16
            @($run.Output | ForEach-Object { $_.ComputerName } | Sort-Object -Unique).Count | Should -Be 16
        }

        It 'liefert die Objekte in der Reihenfolge der Eingabe' {
            $run.Failure | Should -BeNullOrEmpty
            ($run.Output | ForEach-Object { $_.ComputerName }) -join ', ' | Should -Be ($serverNames -join ', ')
        }

        It 'führt ein Ziel, das nicht antwortet, mit dem Status Keine Antwort und ohne Werte' {
            $run.Failure | Should -BeNullOrEmpty
            foreach ($name in 'WEB-NORD-01', 'IMP-WEST-02') {
                $silent = $run.Output | Where-Object { $_.ComputerName -eq $name }
                $silent | Should -Not -BeNullOrEmpty
                $silent.Status | Should -Be 'Keine Antwort'
                $silent.QueueLength | Should -Be $null
                $silent.ResponseMs | Should -Be $null
            }
        }

        It 'schreibt für ein Ziel, das nicht antwortet, keinen Fehler' {
            $run.Failure | Should -BeNullOrEmpty
            $run.Errors | Should -BeNullOrEmpty
        }

        It 'liefert für die übrigen Ziele den Stand, den Get-ImportServiceStatus meldet' {
            $run.Failure | Should -BeNullOrEmpty
            $database = $run.Output | Where-Object { $_.ComputerName -eq 'DB-NORD-01' }
            $database.Status | Should -Be 'Gestoert'
            $database.QueueLength | Should -Be 5
            $database.ResponseMs | Should -Be 800
            @($run.Output | Where-Object { $_.Status -eq 'Bereit' }).Count | Should -Be 12
            @($run.Output | Where-Object { $_.Status -eq 'Gestoert' }).Count | Should -Be 2
        }

        It 'liefert Objekte mit genau den Eigenschaften ComputerName, Status, QueueLength und ResponseMs' {
            $run.Failure | Should -BeNullOrEmpty
            $run.Output.Count | Should -BeGreaterThan 0
            foreach ($item in $run.Output) {
                $item.PSObject.Properties.Name -join ', ' | Should -Be 'ComputerName, Status, QueueLength, ResponseMs'
            }
        }

        It 'ist nach weniger als 8 Sekunden fertig' {
            $run.Failure | Should -BeNullOrEmpty
            $run.Seconds | Should -BeLessThan 8
        }
    }

    Context 'Sechs Ziele mit -ThrottleLimit 1 und mit -ThrottleLimit 6' {

        BeforeAll {
            # Die sechs Ziele antworten nach 0,3 bis 0,5 Sekunden, zusammen
            # nach 2,4 Sekunden.
            $quickNames = 'IMP-SUED-02', 'WEB-OST-01', 'IMP-OST-01', 'IMP-OST-02', 'IMP-WEST-01', 'WEB-WEST-01'
            $singleRun = Invoke-Overview -ComputerName $quickNames -Extra @{ ThrottleLimit = 1 }
            $togetherRun = Invoke-Overview -ComputerName $quickNames -Extra @{ ThrottleLimit = 6 }
        }

        It 'fragt mit -ThrottleLimit 1 nie mehr als ein Ziel zugleich ab: Der Aufruf dauert mindestens 1 Sekunde länger als mit -ThrottleLimit 6' {
            $singleRun.Failure | Should -BeNullOrEmpty
            $togetherRun.Failure | Should -BeNullOrEmpty
            $singleRun.Output.Count | Should -Be 6
            $togetherRun.Output.Count | Should -Be 6
            [math]::Round($singleRun.Seconds, 2) | Should -BeGreaterOrEqual ([math]::Round($togetherRun.Seconds + 1, 2))
        }
    }
}

Describe 'Zusatzaufgabe: Die Übersicht läuft auch unter Windows PowerShell 5.1' -Tag 'Zusatz' -Skip:$windowsPowerShellMissing {

    BeforeAll {
        # Sechs Ziele: fünf antworten nach 0,8 bis 1,2 Sekunden, WEB-NORD-01
        # antwortet nicht. Nacheinander abgefragt dauert das über 7 Sekunden.
        $names = 'IMP-SUED-01', 'DB-SUED-01', 'WEB-NORD-01', 'WEB-SUED-01', 'DB-WEST-01', 'IMP-NORD-02'

        # Das Skript läuft in einem eigenen Prozess unter Windows PowerShell
        # 5.1. Es gibt je Objekt eine Zeile Text aus, davor die Version und
        # danach die Dauer. Es liegt als Datei im Ordner der Prüfdateien, den
        # Pester am Ende entfernt.
        $script = @"
`$ErrorActionPreference = 'Stop'
try {
    'VERSION;{0}.{1}' -f `$PSVersionTable.PSVersion.Major, `$PSVersionTable.PSVersion.Minor
    Import-Module -Name '$($ModuleRoot -replace "'", "''")'
    `$watch = [System.Diagnostics.Stopwatch]::StartNew()
    `$rows = @(Get-ImportServiceOverview -ComputerName '$($names -join "', '")' -ThrottleLimit 6)
    `$watch.Stop()
    foreach (`$row in `$rows) { 'ROW;{0};{1};{2};{3}' -f `$row.ComputerName, `$row.Status, `$row.QueueLength, `$row.ResponseMs }
    'SECONDS;' + [int]`$watch.Elapsed.TotalSeconds
}
catch {
    'FAIL;' + `$_.Exception.Message
}
"@
        # Mit Bytereihenfolge-Marke: Ohne sie liest Windows PowerShell 5.1
        # Umlaute im Pfad des Moduls falsch.
        $scriptPath = Join-Path $TestDrive 'Zusatzaufgabe.ps1'
        [System.IO.File]::WriteAllText($scriptPath, $script, (New-Object System.Text.UTF8Encoding($true)))
        # Was Windows PowerShell 5.1 nebenbei über den Fehlerkanal schreibt
        # (Fortschrittsmeldungen), gehört nicht zum Ergebnis.
        $lines = @(powershell.exe -NoProfile -ExecutionPolicy Bypass -File $scriptPath 2>$null)

        $version = @($lines | Where-Object { "$_" -like 'VERSION;*' }) -replace '^VERSION;'
        $failure = @($lines | Where-Object { "$_" -like 'FAIL;*' }) -replace '^FAIL;'
        $rows = @($lines | Where-Object { "$_" -like 'ROW;*' })
        $seconds = @($lines | Where-Object { "$_" -like 'SECONDS;*' }) -replace '^SECONDS;'
    }

    It 'läuft unter Windows PowerShell 5.1 ohne Fehler' {
        $version | Should -Be '5.1'
        $failure | Should -BeNullOrEmpty
    }

    It 'liefert dort je Ziel ein Objekt in der Reihenfolge der Eingabe, auch für das Ziel, das nicht antwortet' {
        $failure | Should -BeNullOrEmpty
        $rows.Count | Should -Be 6
        ($rows | ForEach-Object { "$_".Split(';')[1] }) -join ', ' | Should -Be ($names -join ', ')
        $rows[0] | Should -Be 'ROW;IMP-SUED-01;Bereit;19;1200'
        $rows[2] | Should -Be 'ROW;WEB-NORD-01;Keine Antwort;;'
    }

    It 'fragt dort die sechs Ziele zugleich ab: fertig nach weniger als 5 Sekunden' {
        $failure | Should -BeNullOrEmpty
        $seconds | Should -Not -BeNullOrEmpty
        [int]$seconds[0] | Should -BeLessThan 5
    }
}
