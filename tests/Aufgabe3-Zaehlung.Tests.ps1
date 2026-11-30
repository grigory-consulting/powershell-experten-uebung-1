<#
    Selbstkontrolle für Übung 5, Aufgabe 3.

    Start aus dem Ordner der Übung:

        Invoke-Pester .\tests\Aufgabe3-Zaehlung.Tests.ps1 -Output Detailed

    Geprüft wird das Modul unter start\MeasurementTools. Die Tests legen bei
    jedem Lauf zwölf Prüfdateien mit je 1000 Zeilen an, in einem Ordner, den
    Pester am Ende entfernt. Die Kursdaten unter daten\ brauchen sie nicht.

    Die Aufrufe mit -ThrottleLimit brauchen PowerShell 7. Der Test zur
    Gleichzeitigkeit wird unter Windows PowerShell 5.1 übersprungen.
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester: Variablen aus BeforeAll werden in den It-Blöcken benutzt.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'ModuleRoot', Justification = 'Pester: Der Parameter wird in BeforeAll benutzt.')]
param(
    # Ordner des Moduls, das geprüft wird.
    [string]$ModuleRoot = (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'start') 'MeasurementTools')
)

BeforeAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
    Import-Module -Name $ModuleRoot -Force

    # Zwölf Prüfdateien mit je 1000 Zeilen. In jeder Datei ist jede 25. Zeile
    # Gestoert (ohne Wert) und jede 10. Zeile, die nicht schon Gestoert ist,
    # Ersatzwert. Je Datei sind das 40 und 80 Zeilen, 880 bleiben OK.
    $folder = Join-Path $TestDrive 'zaehlung neu'
    $null = New-Item -Path $folder -ItemType Directory -Force
    $utf8WithBom = New-Object System.Text.UTF8Encoding($true)
    foreach ($fileNumber in 1..12) {
        $lines = New-Object 'System.Collections.Generic.List[string]'
        $lines.Add('Zeitstempel;Geraet;Wert;Einheit;Status')
        foreach ($rowNumber in 1..1000) {
            $status = 'OK'
            $value = '100,50'
            if ($rowNumber % 25 -eq 0) {
                $status = 'Gestoert'
                $value = ''
            }
            elseif ($rowNumber % 10 -eq 0) {
                $status = 'Ersatzwert'
            }
            $lines.Add(('30.11.2026 00:00;G-{0};{1};kWh;{2}' -f (9000 + $fileNumber), $value, $status))
        }
        $name = 'Pruef{0}_2026-11-30.csv' -f $fileNumber.ToString('00')
        [System.IO.File]::WriteAllText((Join-Path $folder $name), ([string]::Join("`n", $lines.ToArray()) + "`n"), $utf8WithBom)
    }
    $files = @(Get-ChildItem -LiteralPath $folder -Filter '*.csv' | Sort-Object -Property Name | ForEach-Object { $_.FullName })
    $expected = 'Ersatzwert=960, Gestoert=480, OK=10560'

    function Invoke-StatusCount {
        # Ruft Get-StatusCount auf und hält fest, was herauskommt: die
        # Objekte, die Zählung als eine Zeile Text und, falls der Aufruf mit
        # einem Fehler endet, den Fehler.
        param([string[]]$Path, [hashtable]$Extra = @{})

        $run = [pscustomobject]@{ Output = @(); Text = ''; Failure = $null }
        try {
            $run.Output = @(Get-StatusCount -Path $Path @Extra -ErrorAction Stop)
            $run.Text = ($run.Output | ForEach-Object { '{0}={1}' -f $_.Status, $_.Count }) -join ', '
        }
        catch {
            $run.Failure = $_
        }
        $run
    }

    function Invoke-ObservedStatusCount {
        # Ruft Get-StatusCount mit -ThrottleLimit 4 auf. Währenddessen zählt
        # ein Beobachter auf einem eigenen Thread immer wieder die Runspaces
        # dieses Prozesses, die es vor dem Aufruf noch nicht gab. Der Aufruf
        # beginnt erst, wenn der Beobachter bereit ist. Festgehalten wird die
        # größte Zahl, die der Beobachter gesehen hat. Braucht PowerShell 7.
        param([string[]]$Path)

        $ready = New-Object System.Threading.ManualResetEventSlim($false)
        $finished = New-Object System.Threading.ManualResetEventSlim($false)

        $observerScript = {
            param($Ready, $Finished)

            # Was es schon gibt: der Runspace der Sitzung und der des
            # Beobachters.
            $known = @(Get-Runspace | ForEach-Object { $_.Id })
            $most = 0
            $Ready.Set()
            while (-not $Finished.IsSet) {
                $count = @(Get-Runspace | Where-Object { $known -notcontains $_.Id }).Count
                if ($count -gt $most) {
                    $most = $count
                }
                $null = $Finished.Wait(20)
            }
            $most
        }
        $observer = [powershell]::Create()
        $null = $observer.AddScript($observerScript.ToString()).AddArgument($ready).AddArgument($finished)
        $handle = $observer.BeginInvoke()

        $observation = [pscustomobject]@{ Failure = $null; Most = $null }
        try {
            if (-not $ready.Wait(60000)) {
                throw 'Der Beobachter des Tests ist nach 60 Sekunden nicht bereit.'
            }
            $observation.Failure = (Invoke-StatusCount -Path $Path -Extra @{ ThrottleLimit = 4 }).Failure
        }
        finally {
            $finished.Set()
            $observation.Most = @($observer.EndInvoke($handle))[0]
            $observer.Dispose()
        }
        $observation
    }
}

AfterAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
}

Describe 'Aufgabe 3: Zählen auf mehreren Threads' {

    Context 'Ohne -ThrottleLimit bleibt der Befehl, wie er ist' {

        BeforeAll {
            $run = Invoke-StatusCount -Path $files
        }

        It 'zählt die 12000 Messwerte der Prüfdateien je Status, sortiert nach dem Status' {
            $run.Failure | Should -BeNullOrEmpty
            $run.Text | Should -Be $expected
        }
    }

    Context 'Mit -ThrottleLimit 4' {

        BeforeAll {
            $runs = foreach ($round in 1..5) {
                Invoke-StatusCount -Path $files -Extra @{ ThrottleLimit = 4 }
            }
        }

        It 'liefert je Status ein Objekt mit Status und Count, sortiert nach dem Status' {
            $runs[0].Failure | Should -BeNullOrEmpty
            $runs[0].Output.Count | Should -Be 3
            ($runs[0].Output | ForEach-Object { $_.Status }) -join ', ' | Should -Be 'Ersatzwert, Gestoert, OK'
            $runs[0].Output[0].PSObject.Properties.Name -join ', ' | Should -Be 'Status, Count'
        }

        It 'liefert Count als ganze Zahl' {
            $runs[0].Failure | Should -BeNullOrEmpty
            $runs[0].Output.Count | Should -BeGreaterThan 0
            foreach ($item in $runs[0].Output) {
                $item.Count | Should -BeOfType ([int])
            }
        }

        It 'liefert dieselben Zahlen wie ohne -ThrottleLimit' {
            # Geprüft an fünf Aufrufen.
            foreach ($run in $runs) {
                $run.Failure | Should -BeNullOrEmpty
                $run.Text | Should -Be $expected
            }
        }

        It 'verteilt die Dateien auf Threads: Zeitweise arbeiten mindestens zwei zugleich' -Skip:($PSVersionTable.PSVersion.Major -lt 7) {
            $observation = Invoke-ObservedStatusCount -Path $files
            $observation.Failure | Should -BeNullOrEmpty
            $observation.Most | Should -BeGreaterOrEqual 2 -Because 'mit -ThrottleLimit 4 mehrere Threads zugleich arbeiten sollen. Gezählt wurde, wie viele Runspaces während des Aufrufs höchstens zugleich dazukamen'
        }
    }

    Context 'Mit -ThrottleLimit 1' {

        BeforeAll {
            $pipelineRun = [pscustomobject]@{ Text = ''; Failure = $null }
            try {
                $pipelineRun.Text = (Get-ChildItem -LiteralPath $folder -Filter '*.csv' | Get-StatusCount -ThrottleLimit 1 -ErrorAction Stop |
                        ForEach-Object { '{0}={1}' -f $_.Status, $_.Count }) -join ', '
            }
            catch {
                $pipelineRun.Failure = $_
            }
        }

        It 'nimmt die Dateien auch aus der Pipeline' {
            $pipelineRun.Failure | Should -BeNullOrEmpty
            $pipelineRun.Text | Should -Be $expected
        }
    }
}
