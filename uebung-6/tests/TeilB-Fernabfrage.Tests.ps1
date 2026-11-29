<#
    Selbstkontrolle für Übung 6, Teil B: Aufgabe B1, B2 und B3.

    Die Tests brauchen Ihre Sitzungen zu den Importservern. Start aus dem
    Ordner der Übung, mit den Sitzungen in $sessions:

        $container = New-PesterContainer -Path .\tests\TeilB-Fernabfrage.Tests.ps1 -Data @{ Session = $sessions }
        Invoke-Pester -Container $container -Output Detailed

    Geprüft wird das Modul unter start\MeasurementTools, gegen die bekannten
    Daten der vier Importserver. Die Tests lesen nur: Auf den Servern ändern
    sie nichts, und Ihre Sitzungen bleiben, wie sie sind.

    Ohne offene Sitzung sind alle Tests übersprungen. Die Tests zu Aufgabe B3
    laufen erst, wenn eine der übergebenen Sitzungen geschlossen ist: Das ist
    Schritt 1 der Aufgabe.
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester: Variablen aus BeforeAll werden in den Testblöcken benutzt.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Pester: Die Parameter werden in BeforeAll benutzt.')]
param(
    # Ordner des Moduls, das geprüft wird.
    [string]$ModuleRoot = (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'start') 'MeasurementTools'),

    # Sitzungen zu den Importservern.
    [System.Management.Automation.Runspaces.PSSession[]]$Session
)

BeforeAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
    Import-Module -Name $ModuleRoot -Force

    # Was auf den vier Importservern liegt.
    $knownServers = @{
        'imp-nord-01' = @{ Site = 'Nord'; Version = '2.4.1'; QueueLength = 12; ErrorCount = 5; Codes = 'E4012, E4031, E5003' }
        'imp-sued-01' = @{ Site = 'Sued'; Version = '2.4.1'; QueueLength = 19; ErrorCount = 3; Codes = 'E4031, E5003' }
        'imp-west-01' = @{ Site = 'West'; Version = '2.3.9'; QueueLength = 44; ErrorCount = 1; Codes = 'E5003' }
        'imp-ost-01'  = @{ Site = 'Ost'; Version = '2.4.1'; QueueLength = 7; ErrorCount = 2; Codes = 'E4012, E4031' }
    }

    $allSessions = @($Session | Where-Object { $_ })
    $openSessions = @($allSessions | Where-Object { $_.State -eq 'Opened' })
    $closedSessions = @($allSessions | Where-Object { $_.State -ne 'Opened' })

    # Welcher Server hinter welcher offenen Sitzung steht, fragt die Prüfung
    # selbst ab: je Sitzung der Name, den der Server sich gibt.
    $serverNames = @{}
    foreach ($current in $openSessions) {
        $serverNames[$current.InstanceId] = "$(Invoke-Command -Session $current -ScriptBlock { [Environment]::MachineName })"
    }

    $noSessionReason = $null
    if ($openSessions.Count -eq 0) {
        $noSessionReason = 'keine offene Sitzung übergeben wurde (README, Teil B, Sitzungen aufbauen; Aufruf mit New-PesterContainer -Data @{ Session = $sessions })'
    }
    else {
        $unknown = @($serverNames.Values | Where-Object { -not $knownServers.ContainsKey($_) })
        if ($unknown.Count -gt 0) {
            $noSessionReason = "eine Sitzung nicht zu einem der vier Importserver führt: $($unknown -join ', ')"
        }
    }

    function Get-Expected {
        # Liefert die bekannten Werte des Servers hinter einer offenen Sitzung,
        # dazu in Server den Namen, den der Server sich gibt.
        param([System.Management.Automation.Runspaces.PSSession]$From)

        $name = $serverNames[$From.InstanceId]
        $expected = $knownServers[$name].Clone()
        $expected.Server = $name
        $expected
    }

    function Measure-BusySession {
        # Führt einen Aufruf aus und beobachtet dabei von einem eigenen
        # Runspace aus, wie viele der Sitzungen zugleich beschäftigt sind.
        # Liefert den höchsten Wert.
        param([System.Management.Automation.Runspaces.PSSession[]]$Watch, [scriptblock]$Action)

        $state = [hashtable]::Synchronized(@{ Stop = $false; Maximum = 0 })
        $observer = [powershell]::Create()
        $null = $observer.AddScript({
                param($sessions, $state)
                while (-not $state.Stop) {
                    $busy = 0
                    foreach ($watched in $sessions) {
                        if ("$($watched.Availability)" -eq 'Busy') { $busy++ }
                    }
                    if ($busy -gt $state.Maximum) { $state.Maximum = $busy }
                    [System.Threading.Thread]::SpinWait(200)
                }
            }).AddArgument($Watch).AddArgument($state)
        $handle = $observer.BeginInvoke()
        try {
            Start-Sleep -Milliseconds 50
            $null = & $Action
        }
        finally {
            $state.Stop = $true
            $null = $observer.EndInvoke($handle)
            $observer.Dispose()
        }
        $state.Maximum
    }
}

AfterAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
}

Describe 'Aufgabe B1: Vier Sitzungen, ein Stand' {

    BeforeAll {
        $states = @()
        if (-not $noSessionReason) {
            $states = @(Get-ImportServerState -Session $openSessions)
        }
    }

    BeforeEach {
        if ($noSessionReason) {
            Set-ItResult -Skipped -Because $noSessionReason
        }
    }

    It 'liefert je Sitzung genau ein Ergebnis' {
        $states.Count | Should -Be $openSessions.Count
    }

    It 'liefert Objekte mit genau den Eigenschaften Server, Site, Version, Status und QueueLength' {
        $states.Count | Should -Be $openSessions.Count
        foreach ($state in $states) {
            @($state.PSObject.Properties | ForEach-Object { $_.Name }) -join ', ' | Should -Be 'Server, Site, Version, Status, QueueLength'
        }
    }

    It 'nennt je Server seinen Namen, wie der Server ihn meldet, und den Stand aus seiner Datei dienst.json' {
        foreach ($current in $openSessions) {
            $expected = Get-Expected -From $current
            $state = @($states | Where-Object { $_.Server -eq $expected.Server })
            $state.Count | Should -Be 1 -Because "für $($expected.Server) genau ein Objekt erwartet ist"
            $state[0].Server | Should -BeExactly $expected.Server -Because 'Server der Name ist, den der Server selbst meldet'
            $state[0].Site | Should -Be $expected.Site
            $state[0].Version | Should -Be $expected.Version
            $state[0].Status | Should -Be 'Bereit'
            $state[0].QueueLength | Should -Be $expected.QueueLength
        }
    }

    It 'liefert die Ergebnisse in der Reihenfolge, in der die Sitzungen übergeben wurden' {
        $forward = @($openSessions)
        $backward = @($openSessions)
        [array]::Reverse($backward)
        $rotated = @($openSessions | Select-Object -Skip 1) + @($openSessions | Select-Object -First 1)

        foreach ($order in $forward, $backward, $rotated, $backward, $forward, $rotated) {
            $expectedOrder = @($order | ForEach-Object { (Get-Expected -From $_).Server }) -join ', '
            $answer = @(Get-ImportServerState -Session $order)
            @($answer | ForEach-Object { $_.Server }) -join ', ' | Should -Be $expectedOrder
        }
    }

    It 'fragt die Server gleichzeitig ab: Zeitweise sind mindestens zwei Sitzungen zugleich beschäftigt' {
        if ($openSessions.Count -lt 2) {
            Set-ItResult -Skipped -Because 'dafür mindestens zwei offene Sitzungen nötig sind'
        }
        $highest = 0
        foreach ($attempt in 1..5) {
            $seen = Measure-BusySession -Watch $openSessions -Action { Get-ImportServerState -Session $openSessions }
            if ($seen -gt $highest) { $highest = $seen }
            if ($highest -ge 2) { break }
        }
        $highest | Should -BeGreaterOrEqual 2
    }
}

Describe 'Aufgabe B2: Vor Ort filtern' {

    BeforeAll {
        $summaries = @()
        if (-not $noSessionReason) {
            $summaries = @(Get-ImportErrorSummary -Session $openSessions)
        }
    }

    BeforeEach {
        if ($noSessionReason) {
            Set-ItResult -Skipped -Because $noSessionReason
        }
    }

    It 'liefert je Sitzung genau ein Objekt' {
        $summaries.Count | Should -Be $openSessions.Count
    }

    It 'zählt je Server die Fehlereinträge seiner Logs' {
        foreach ($current in $openSessions) {
            $expected = Get-Expected -From $current
            $summary = @($summaries | Where-Object { $_.Server -eq $expected.Server })
            $summary.Count | Should -Be 1 -Because "für $($expected.Server) genau ein Objekt erwartet ist"
            $summary[0].ErrorCount | Should -Be $expected.ErrorCount -Because "das die Zahl der Fehlereinträge auf $($expected.Server) ist"
        }
    }

    It 'liefert Objekte mit genau den Eigenschaften Server, ErrorCount, Codes und Problem' {
        $summaries.Count | Should -Be $openSessions.Count
        foreach ($summary in $summaries) {
            @($summary.PSObject.Properties | ForEach-Object { $_.Name }) -join ', ' | Should -Be 'Server, ErrorCount, Codes, Problem'
        }
    }

    It 'nennt in Codes je Server die Fehlercodes seiner Einträge, jeden einmal, sortiert' {
        foreach ($current in $openSessions) {
            $expected = Get-Expected -From $current
            $summary = @($summaries | Where-Object { $_.Server -eq $expected.Server })
            $summary.Count | Should -Be 1 -Because "für $($expected.Server) genau ein Objekt erwartet ist"
            @($summary[0].Codes) -join ', ' | Should -Be $expected.Codes -Because "das die Codes auf $($expected.Server) sind"
        }
    }

    It 'liefert die Objekte in der Reihenfolge, in der die Sitzungen übergeben wurden' {
        $forward = @($openSessions)
        $backward = @($openSessions)
        [array]::Reverse($backward)
        $rotated = @($openSessions | Select-Object -Skip 1) + @($openSessions | Select-Object -First 1)

        foreach ($order in $forward, $backward, $rotated, $backward, $forward, $rotated) {
            $expectedOrder = @($order | ForEach-Object { (Get-Expected -From $_).Server }) -join ', '
            $answer = @(Get-ImportErrorSummary -Session $order)
            @($answer | ForEach-Object { $_.Server }) -join ', ' | Should -Be $expectedOrder
        }
    }

    It 'holt je Sitzung genau ein Objekt über die Leitung, nicht die Zeilen der Logs' {
        # Für diesen Test bekommt das Modul einen Stellvertreter für
        # Invoke-Command: Er ruft das echte Invoke-Command mit denselben
        # Angaben auf und zählt, was aus den Sitzungen zurückkommt. Er steht
        # im Modul selbst, damit auch $using: im Skriptblock gilt.
        $module = Get-Module -Name MeasurementTools
        $transferred = & $module {
            $script:transferred = [System.Collections.Generic.List[object]]::new()
            function script:Invoke-Command {
                $result = @(Microsoft.PowerShell.Core\Invoke-Command @args)
                $script:transferred.AddRange($result)
                $result
            }
            , $script:transferred
        }
        try {
            $null = Get-ImportErrorSummary -Session $openSessions
        }
        finally {
            & $module {
                Remove-Item -Path Function:\Invoke-Command
                Remove-Variable -Name transferred -Scope Script
            }
        }
        $transferred.Count | Should -Be $openSessions.Count -Because 'je Server ein fertiges Ergebnis reicht und jede Zeile mehr über die Leitung geht'
    }

    It 'fragt die Server gleichzeitig ab: Zeitweise sind mindestens zwei Sitzungen zugleich beschäftigt' {
        if ($openSessions.Count -lt 2) {
            Set-ItResult -Skipped -Because 'dafür mindestens zwei offene Sitzungen nötig sind'
        }
        $highest = 0
        foreach ($attempt in 1..5) {
            $seen = Measure-BusySession -Watch $openSessions -Action { Get-ImportErrorSummary -Session $openSessions }
            if ($seen -gt $highest) { $highest = $seen }
            if ($highest -ge 2) { break }
        }
        $highest | Should -BeGreaterOrEqual 2
    }
}

Describe 'Aufgabe B3: Ein Ziel fällt aus' {

    BeforeAll {
        $skipReason = $noSessionReason
        if (-not $skipReason -and $closedSessions.Count -eq 0) {
            $skipReason = 'dafür eine der übergebenen Sitzungen geschlossen sein muss (README, Aufgabe B3, Schritt 1)'
        }

        $summaries = @()
        $callErrors = @()
        $callFailure = $null
        if (-not $skipReason) {
            # Bricht der Aufruf mit einem Fehler ab, bleibt das Ergebnis leer,
            # und der Fehler steht in $callFailure.
            try {
                $summaries = @(Get-ImportErrorSummary -Session $allSessions -ErrorVariable callErrors -ErrorAction SilentlyContinue)
            }
            catch {
                $callFailure = $_
            }
            $closedPositions = @(0..($allSessions.Count - 1) | Where-Object { $allSessions[$_].State -ne 'Opened' })
            $openPositions = @(0..($allSessions.Count - 1) | Where-Object { $allSessions[$_].State -eq 'Opened' })
        }
    }

    BeforeEach {
        if ($skipReason) {
            Set-ItResult -Skipped -Because $skipReason
        }
    }

    It 'liefert je Sitzung genau ein Objekt, auch für die geschlossene' {
        $summaries.Count | Should -Be $allSessions.Count
    }

    It 'nennt für die geschlossene Sitzung in Problem, was nicht geklappt hat' {
        $summaries.Count | Should -Be $allSessions.Count
        foreach ($position in $closedPositions) {
            $summaries[$position].PSObject.Properties.Name | Should -Contain 'Problem'
            $summaries[$position].Problem | Should -Not -BeNullOrEmpty
        }
    }

    It 'lässt ErrorCount für die geschlossene Sitzung leer: keine Zahl, auch keine 0' {
        $summaries.Count | Should -Be $allSessions.Count
        foreach ($position in $closedPositions) {
            $summaries[$position].PSObject.Properties.Name | Should -Contain 'ErrorCount'
            $summaries[$position].ErrorCount | Should -Be $null
            @($summaries[$position].Codes).Count | Should -Be 0
        }
    }

    It 'nennt auch für die geschlossene Sitzung einen Server' {
        $summaries.Count | Should -Be $allSessions.Count
        foreach ($position in $closedPositions) {
            $summaries[$position].Server | Should -Not -BeNullOrEmpty
        }
    }

    It 'liefert für die offenen Sitzungen weiter die Zahlen, an ihrer Stelle in der Reihenfolge, mit leerem Problem' {
        $summaries.Count | Should -Be $allSessions.Count
        foreach ($position in $openPositions) {
            $expected = Get-Expected -From $allSessions[$position]
            $summaries[$position].Server | Should -Be $expected.Server
            $summaries[$position].ErrorCount | Should -Be $expected.ErrorCount
            $summaries[$position].PSObject.Properties.Name | Should -Contain 'Problem'
            $summaries[$position].Problem | Should -BeNullOrEmpty
        }
    }

    It 'schreibt für die geschlossene Sitzung keinen Fehler und bricht nicht ab: Der Ausfall steht im Ergebnis' {
        "$callFailure" | Should -BeNullOrEmpty
        $callErrors.Count | Should -Be 0
    }
}
