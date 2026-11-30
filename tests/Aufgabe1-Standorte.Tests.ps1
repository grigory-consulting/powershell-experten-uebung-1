<#
    Selbstkontrolle für Übung 5, Aufgabe 1.

    Start aus dem Ordner der Übung:

        Invoke-Pester .\tests\Aufgabe1-Standorte.Tests.ps1 -Output Detailed

    Geprüft wird das Modul unter start\MeasurementTools. Die Tests legen ihre
    Prüfdateien bei jedem Lauf selbst an, in einem Ordner, den Pester am Ende
    entfernt. Die Kursdaten unter daten\ brauchen sie nicht.

    Ein Lauf dauert einige Sekunden: Die Tests rufen Get-SiteSummary mehrmals
    mit -UseJob auf.

    Der Test zur Gleichzeitigkeit braucht PowerShell 7. Unter Windows
    PowerShell 5.1 wird er übersprungen.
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

    $header = 'Zeitstempel;Geraet;Wert;Einheit;Status'

    function Initialize-SiteFolder {
        # Legt einen Ordner mit vier Messwertdateien für drei Standorte an:
        # Nord mit zwei Dateien, Sued und West mit je einer. Der Ordnername
        # enthält ein Leerzeichen.
        param([string]$Name)

        $folder = Join-Path (Join-Path $TestDrive $Name) 'messwerte neu'
        $null = New-Item -Path $folder -ItemType Directory -Force
        [System.IO.File]::WriteAllText((Join-Path $folder 'Nord_2026-11-30.csv'), "$header`n30.11.2026 23:15;G-9001;100,50;kWh;OK`n30.11.2026 23:30;G-9001;;kWh;Gestoert`n")
        [System.IO.File]::WriteAllText((Join-Path $folder 'Nord_2026-12-01.csv'), "$header`n01.12.2026 00:00;G-9001;10,25;kWh;OK`n")
        [System.IO.File]::WriteAllText((Join-Path $folder 'Sued_2026-11-30.csv'), "$header`n30.11.2026 23:15;G-9002;10,00;kWh;OK`n30.11.2026 23:30;G-9002;10,25;kWh;OK`n")
        [System.IO.File]::WriteAllText((Join-Path $folder 'West_2026-11-30.csv'), "$header`n30.11.2026 23:15;G-9003;1,00;kWh;OK`n30.11.2026 23:30;G-9003;2,00;kWh;OK`n")
        $folder
    }

    function Invoke-SiteSummary {
        # Ruft Get-SiteSummary auf und hält fest, was herauskommt: die
        # Objekte, die Fehler aus dem Fehlerstrom, einen Fehler, der den
        # Aufruf beendet hat, und die Zahl der Jobs, die danach zusätzlich in
        # der Sitzung stehen. Solche Jobs räumt die Funktion weg.
        param([string]$Folder, [hashtable]$Extra = @{})

        # Der Aufruf hängt nicht davon ab, was in der Sitzung als
        # $ErrorActionPreference eingestellt ist.
        $arguments = @{ ErrorAction = 'Continue' }
        foreach ($key in $Extra.Keys) {
            $arguments[$key] = $Extra[$key]
        }

        $run = [pscustomobject]@{ Output = @(); Errors = @(); Failure = $null; LeftoverJobs = 0 }
        $files = @(Get-ChildItem -LiteralPath $Folder -Filter '*.csv' | Sort-Object -Property Name | ForEach-Object { $_.FullName })
        $jobsBefore = @(Get-Job | ForEach-Object { $_.Id })

        try {
            $all = @(Get-SiteSummary -Path $files @arguments 2>&1)
            $run.Errors = @($all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
            $run.Output = @($all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
        }
        catch {
            $run.Failure = $_
        }

        $leftover = @(Get-Job | Where-Object { $jobsBefore -notcontains $_.Id })
        $run.LeftoverJobs = $leftover.Count
        $leftover | Remove-Job -Force
        $run
    }

    function Invoke-ObservedSiteSummary {
        # Ruft Get-SiteSummary mit -UseJob auf. Währenddessen zählt ein
        # Beobachter auf einem eigenen Thread immer wieder die Kindprozesse
        # der Sitzung: Prozesse mit dem Namen der laufenden PowerShell, deren
        # Elternprozess diese Sitzung ist und die es vor dem Aufruf noch
        # nicht gab. Der Aufruf beginnt erst, wenn der Beobachter bereit ist.
        # Festgehalten wird die größte Zahl, die der Beobachter gesehen hat.
        # Braucht PowerShell 7.
        param([string]$Folder)

        $ready = New-Object System.Threading.ManualResetEventSlim($false)
        $finished = New-Object System.Threading.ManualResetEventSlim($false)
        $shellName = (Get-Process -Id $PID).ProcessName

        $observerScript = {
            param($Ready, $Finished, [int]$SessionId, [string]$ShellName)

            $known = $null
            $most = 0
            while (-not $Finished.IsSet) {
                $children = @(Get-Process -Name $ShellName -ErrorAction SilentlyContinue |
                        Where-Object { $_.Parent.Id -eq $SessionId } |
                        ForEach-Object { $_.Id })
                if ($null -eq $known) {
                    # Die erste Zählung hält fest, was es schon gibt.
                    $known = $children
                    $Ready.Set()
                }
                else {
                    $count = @($children | Where-Object { $known -notcontains $_ }).Count
                    if ($count -gt $most) {
                        $most = $count
                    }
                }
                $null = $Finished.Wait(20)
            }
            $most
        }
        $observer = [powershell]::Create()
        $null = $observer.AddScript($observerScript.ToString()).AddArgument($ready).AddArgument($finished).AddArgument($PID).AddArgument($shellName)
        $handle = $observer.BeginInvoke()

        $observation = [pscustomobject]@{ Failure = $null; Most = $null }
        try {
            if (-not $ready.Wait(60000)) {
                throw 'Der Beobachter des Tests ist nach 60 Sekunden nicht bereit.'
            }
            $observation.Failure = (Invoke-SiteSummary -Folder $Folder -Extra @{ UseJob = $true }).Failure
        }
        finally {
            $finished.Set()
            $observation.Most = @($observer.EndInvoke($handle))[0]
            $observer.Dispose()
        }
        $observation
    }

    # Ordner ohne Störung.
    $cleanFolder = Initialize-SiteFolder -Name 'ohne Stoerung'

    # Ordner mit Störung: West bekommt eine zweite Datei. Ihre ersten drei
    # Zeilen sind lesbar, der Wert der vierten nicht.
    $brokenFolder = Initialize-SiteFolder -Name 'mit Stoerung'
    [System.IO.File]::WriteAllText((Join-Path $brokenFolder 'West_2026-12-01.csv'), "$header`n01.12.2026 00:00;G-9003;4,00;kWh;OK`n01.12.2026 00:15;G-9003;5,00;kWh;OK`n01.12.2026 00:30;G-9003;6,00;kWh;OK`n01.12.2026 00:45;G-9003;kaputt;kWh;OK`n")

    # Ordner für den Test zur Gleichzeitigkeit: drei Standorte mit je einer
    # Datei von 1440 Zeilen, so viele wie eine Tagesdatei der Kursdaten.
    $busyFolder = Join-Path (Join-Path $TestDrive 'gleichzeitig') 'messwerte neu'
    $null = New-Item -Path $busyFolder -ItemType Directory -Force
    $busyRows = [string]::Join("`n", @(foreach ($rowNumber in 1..1440) { '30.11.2026 23:15;G-9004;100,50;kWh;OK' }))
    foreach ($site in 'Nord', 'Sued', 'West') {
        [System.IO.File]::WriteAllText((Join-Path $busyFolder "$($site)_2026-11-30.csv"), "$header`n$busyRows`n")
    }
}

AfterAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
}

Describe 'Aufgabe 1: Standorte in eigenen Prozessen auswerten' {

    Context 'Ohne -UseJob bleibt der Befehl, wie er ist' {

        BeforeAll {
            $cleanRun = Invoke-SiteSummary -Folder $cleanFolder
            $brokenRun = Invoke-SiteSummary -Folder $brokenFolder
        }

        It 'liefert je Standort ein Objekt mit FileCount, RowCount, InvalidCount und Sum' {
            $cleanRun.Failure | Should -BeNullOrEmpty
            $cleanRun.Errors | Should -BeNullOrEmpty
            ($cleanRun.Output | ForEach-Object { $_.Site }) -join ', ' | Should -Be 'Nord, Sued, West'
            $north = $cleanRun.Output | Where-Object { $_.Site -eq 'Nord' }
            $north.FileCount | Should -Be 2
            $north.RowCount | Should -Be 3
            $north.InvalidCount | Should -Be 1
            $north.Sum | Should -Be 110.75
        }

        It 'meldet einen Standort mit einer unlesbaren Zeile als Fehler und liefert die übrigen Standorte' {
            $brokenRun.Failure | Should -BeNullOrEmpty
            ($brokenRun.Output | ForEach-Object { $_.Site }) -join ', ' | Should -Be 'Nord, Sued'
            @($brokenRun.Errors | Where-Object { $_.TargetObject -eq 'West' }).Count | Should -Be 1
        }
    }

    Context 'Mit -UseJob' {

        BeforeAll {
            $serialRun = Invoke-SiteSummary -Folder $cleanFolder
            $jobRun = Invoke-SiteSummary -Folder $cleanFolder -Extra @{ UseJob = $true }
        }

        It 'liefert für jeden Standort dieselben Zahlen wie ohne -UseJob' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $jobRun.Errors | Should -BeNullOrEmpty
            $jobRun.Output.Count | Should -Be 3
            foreach ($expected in $serialRun.Output) {
                $actual = $jobRun.Output | Where-Object { $_.Site -eq $expected.Site }
                $actual | Should -Not -BeNullOrEmpty
                $actual.FileCount | Should -Be $expected.FileCount
                $actual.RowCount | Should -Be $expected.RowCount
                $actual.InvalidCount | Should -Be $expected.InvalidCount
                $actual.Sum | Should -Be $expected.Sum
            }
        }

        It 'liefert Objekte mit genau den Eigenschaften Site, FileCount, RowCount, InvalidCount, Sum und ProcessId' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $jobRun.Output.Count | Should -BeGreaterThan 0
            foreach ($item in $jobRun.Output) {
                $item.PSObject.Properties.Name -join ', ' | Should -Be 'Site, FileCount, RowCount, InvalidCount, Sum, ProcessId'
            }
        }

        It 'wertet jeden Standort in einem eigenen Prozess aus, keinen im Prozess der Sitzung' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $processIds = @($jobRun.Output | ForEach-Object { $_.ProcessId })
            @($processIds | Sort-Object -Unique).Count | Should -Be 3
            $processIds | Should -Not -Contain $PID
        }

        It 'wertet die Standorte gleichzeitig aus: Zeitweise laufen alle Prozesse zugleich' -Skip:($PSVersionTable.PSVersion.Major -lt 7) {
            $observation = Invoke-ObservedSiteSummary -Folder $busyFolder
            $observation.Failure | Should -BeNullOrEmpty
            $observation.Most | Should -BeGreaterOrEqual 3 -Because 'die Prüfdateien drei Standorte haben. Gezählt wurde, wie viele Prozesse des Aufrufs höchstens zugleich liefen'
        }

        It 'lässt keinen Job in der Sitzung zurück' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $jobRun.LeftoverJobs | Should -Be 0
        }
    }

    Context 'Mit -UseJob, wenn die Auswertung eines Standorts scheitert' {

        BeforeAll {
            $jobRun = Invoke-SiteSummary -Folder $brokenFolder -Extra @{ UseJob = $true }
            $stopRun = Invoke-SiteSummary -Folder $brokenFolder -Extra @{ UseJob = $true; ErrorAction = 'Stop' }
        }

        It 'liefert die übrigen Standorte mit ihren Zahlen' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $north = $jobRun.Output | Where-Object { $_.Site -eq 'Nord' }
            $south = $jobRun.Output | Where-Object { $_.Site -eq 'Sued' }
            $north.RowCount | Should -Be 3
            $north.Sum | Should -Be 110.75
            $south.RowCount | Should -Be 2
            $south.Sum | Should -Be 20.25
        }

        It 'gibt für den gescheiterten Standort kein Objekt aus' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $jobRun.Output.Count | Should -BeGreaterThan 0
            @($jobRun.Output | Where-Object { $_.Site -eq 'West' }).Count | Should -Be 0
        }

        It 'schreibt für den gescheiterten Standort einen Fehler, der den Standort als TargetObject trägt' {
            $jobRun.Failure | Should -BeNullOrEmpty
            @($jobRun.Errors | Where-Object { $_.TargetObject -eq 'West' }).Count | Should -BeGreaterThan 0
        }

        It 'lässt auch dann keinen Job in der Sitzung zurück' {
            $jobRun.Failure | Should -BeNullOrEmpty
            $jobRun.LeftoverJobs | Should -Be 0
        }

        It 'endet mit -ErrorAction Stop mit diesem Fehler, den try und catch fangen, und lässt keinen Job zurück' {
            $stopRun.Failure | Should -Not -BeNullOrEmpty
            $stopRun.Failure.TargetObject | Should -Be 'West'
            $stopRun.LeftoverJobs | Should -Be 0
        }
    }
}
