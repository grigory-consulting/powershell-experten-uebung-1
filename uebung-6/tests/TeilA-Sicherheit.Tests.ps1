<#
    Selbstkontrolle für Übung 6, Teil A: Aufgabe A1 und Aufgabe A2.

    Start aus dem Ordner der Übung:

        Invoke-Pester .\tests\TeilA-Sicherheit.Tests.ps1 -Output Detailed

    Geprüft wird das Modul unter start\MeasurementTools. Die Tests arbeiten
    in einem eigenen Ordner, den Pester anlegt und am Ende entfernt. Ihre
    Ablage für Anmeldedaten, Ihr signiertes Modul und die Zertifikatspeicher
    fassen sie nicht an.

    Die Tests zu Aufgabe A1 signieren eine Kopie des Moduls mit Ihrem
    Zertifikat aus Schritt 1 der Aufgabe. Fehlt das Zertifikat, sind sie
    übersprungen und nennen den Grund. Liegt auch das zweite Zertifikat aus
    Schritt 4 im Speicher, signieren sie damit eine Datei der Kopie neu;
    ohne dieses Zertifikat ist der Test dazu übersprungen und nennt den
    Grund. Signaturen gibt es nur unter Windows:
    Auf anderen Systemen sind die Tests zu Aufgabe A1 und einige zu Aufgabe A2
    übersprungen.
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester: Variablen aus BeforeAll und BeforeDiscovery werden in den Testblöcken benutzt.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'ModuleRoot', Justification = 'Pester: Der Parameter wird in BeforeAll benutzt.')]
param(
    # Ordner des Moduls, das geprüft wird.
    [string]$ModuleRoot = (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'start') 'MeasurementTools')
)

BeforeDiscovery {
    # $IsWindows gibt es erst ab PowerShell 6. Windows PowerShell 5.1 läuft
    # immer unter Windows.
    $notWindows = -not ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows)
}

BeforeAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
    Import-Module -Name $ModuleRoot -Force

    function Get-TestCredential {
        # Liefert Anmeldedaten mit einem Testwert als Passwort.
        param([string]$UserName, [string]$Secret)

        $secure = New-Object System.Security.SecureString
        foreach ($character in $Secret.ToCharArray()) {
            $secure.AppendChar($character)
        }
        New-Object System.Management.Automation.PSCredential $UserName, $secure
    }
}

AfterAll {
    Get-Module -Name MeasurementTools | Remove-Module -Force
}

Describe 'Aufgabe A1: Modul signieren und prüfen' -Skip:$notWindows {

    BeforeAll {
        $subject = "CN=Kurs Signatur $env:USERNAME"
        $certificate = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert |
            Where-Object { $_.Subject -eq $subject -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) } |
            Sort-Object NotAfter -Descending |
            Select-Object -First 1

        $foreignSubject = "CN=Kurs Signatur Fremd $env:USERNAME"
        $foreignCertificate = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert |
            Where-Object { $_.Subject -eq $foreignSubject -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) } |
            Sort-Object NotAfter -Descending |
            Select-Object -First 1

        $skipReason = $null
        if (-not $certificate) {
            $skipReason = "im Speicher Cert:\CurrentUser\My kein gültiges Zertifikat zum Signieren mit dem Betreff '$subject' liegt (README, Aufgabe A1, Schritt 1)"
            return
        }

        # Eine Kopie des Moduls, wie sie ausgeliefert würde. Dazu kommen zwei
        # Dateien: eine Formatdatei und eine Textdatei.
        $moduleCopy = Join-Path (Join-Path $TestDrive 'auslieferung') 'MeasurementTools'
        $null = New-Item -Path (Split-Path -Parent $moduleCopy) -ItemType Directory -Force
        Copy-Item -LiteralPath $ModuleRoot -Destination $moduleCopy -Recurse
        $formatFile = 'MeasurementTools.Format.ps1xml'
        [System.IO.File]::WriteAllText((Join-Path $moduleCopy $formatFile), "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<Configuration>`n  <ViewDefinitions />`n</Configuration>`n")
        [System.IO.File]::WriteAllText((Join-Path $moduleCopy 'LIESMICH.txt'), 'Hinweise zur Auslieferung')

        # Signiert werden alle .ps1, .psm1 und .psd1. Die Formatdatei bleibt
        # ohne Signatur.
        $filesToSign = @(Get-ChildItem -LiteralPath $moduleCopy -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.psm1', '.psd1' })
        $signingResult = @(Set-AuthenticodeSignature -FilePath $filesToSign.FullName -Certificate $certificate -HashAlgorithm SHA256)
        $notSigned = @($signingResult | Where-Object { "$($_.Status)" -notin 'Valid', 'UnknownError' })
        if ($notSigned.Count -gt 0) {
            throw "Die Kopie des Moduls ließ sich mit dem Zertifikat '$subject' nicht signieren: $($notSigned[0].StatusMessage)"
        }

        # Mit dem zweiten Zertifikat wird eine Datei neu signiert, wie von
        # jemand anderem.
        $foreignFile = Join-Path 'Public' 'Get-ImportServerState.ps1'
        if ($foreignCertificate) {
            $foreignResult = @(Set-AuthenticodeSignature -FilePath (Join-Path $moduleCopy $foreignFile) -Certificate $foreignCertificate -HashAlgorithm SHA256)
            if ("$($foreignResult[0].Status)" -notin 'Valid', 'UnknownError') {
                throw "Die Datei $foreignFile ließ sich mit dem Zertifikat '$foreignSubject' nicht signieren: $($foreignResult[0].StatusMessage)"
            }
        }

        # Eine der signierten Dateien bekommt danach ein Leerzeichen mehr.
        $changedFile = Join-Path 'Private' 'ConvertTo-MeasurementValue.ps1'
        $changedPath = Join-Path $moduleCopy $changedFile
        $text = [System.IO.File]::ReadAllText($changedPath)
        [System.IO.File]::WriteAllText($changedPath, $text.Replace('function ConvertTo-MeasurementValue', 'function  ConvertTo-MeasurementValue'), (New-Object System.Text.UTF8Encoding($true)))

        $expectedFiles = @(
            Get-ChildItem -LiteralPath $moduleCopy -Recurse -File |
                Where-Object { $_.Extension -in '.ps1', '.psm1', '.psd1', '.ps1xml' } |
                ForEach-Object { $_.FullName.Substring($moduleCopy.Length + 1) } |
                Sort-Object
        )
        $unchangedFiles = @($expectedFiles | Where-Object { $_ -ne $changedFile -and $_ -ne $formatFile })
        $ownSignedFiles = @($unchangedFiles | Where-Object { -not $foreignCertificate -or $_ -ne $foreignFile })

        $report = @(Test-ModuleSignature -Path $moduleCopy)

        # Derselbe Ordner, geprüft gegen den Fingerabdruck Ihres Zertifikats.
        $thumbprintReport = @()
        $thumbprintFailure = $null
        try {
            $thumbprintReport = @(Test-ModuleSignature -Path $moduleCopy -Thumbprint $certificate.Thumbprint -ErrorAction Stop)
        }
        catch {
            $thumbprintFailure = "Test-ModuleSignature -Thumbprint endete mit einem Fehler: $($_.Exception.Message)"
        }

        function Get-ReportEntry {
            # Liefert die Zeile des Berichts zu einer Datei.
            param([string]$File, [object[]]$From = $report)

            @($From | Where-Object { $_.File -eq $File })
        }
    }

    BeforeEach {
        if ($skipReason) {
            Set-ItResult -Skipped -Because $skipReason
        }
    }

    It 'meldet je Skriptdatei des Moduls genau ein Objekt, auch für die Dateien in den Unterordnern' {
        $report.Count | Should -Be $expectedFiles.Count
    }

    It 'nennt in File den Pfad der Datei unterhalb des Modulordners' {
        (@($report | ForEach-Object { $_.File }) | Sort-Object) -join ', ' | Should -Be ($expectedFiles -join ', ')
    }

    It 'lässt Dateien aus, die keine Skriptdateien sind' {
        @($report | Where-Object { $_.File -like '*.txt' }).Count | Should -Be 0
    }

    It 'meldet auch eine Datei mit der Endung .ps1xml' {
        (Get-ReportEntry -File $formatFile).Count | Should -Be 1
    }

    It 'meldet für Manifest und Skriptmodul den Status ihrer Signatur' {
        foreach ($file in 'MeasurementTools.psd1', 'MeasurementTools.psm1') {
            $entry = Get-ReportEntry -File $file
            $entry.Count | Should -Be 1 -Because "für $file genau eine Zeile erwartet ist"
            "$($entry[0].Status)" | Should -BeIn 'UnknownError', 'Valid' -Because "$file signiert und unverändert ist"
        }
    }

    It 'meldet für jede signierte, unveränderte Datei UnknownError oder, wenn der Rechner dem Zertifikat vertraut, Valid' {
        foreach ($file in $unchangedFiles) {
            $entry = Get-ReportEntry -File $file
            $entry.Count | Should -Be 1 -Because "für $file genau eine Zeile erwartet ist"
            "$($entry[0].Status)" | Should -BeIn 'UnknownError', 'Valid' -Because "$file signiert und unverändert ist"
        }
    }

    It 'meldet für eine Datei ohne Signatur den Status NotSigned und einen leeren Signer' {
        $entry = Get-ReportEntry -File $formatFile
        $entry.Count | Should -Be 1
        "$($entry[0].Status)" | Should -Be 'NotSigned'
        $entry[0].PSObject.Properties.Name | Should -Contain 'Signer'
        $entry[0].Signer | Should -BeNullOrEmpty
    }

    It 'nennt in Signer den Betreff des Zertifikats, mit dem die Datei signiert ist' {
        $entry = Get-ReportEntry -File 'MeasurementTools.psd1'
        $entry.Count | Should -Be 1
        $entry[0].Signer | Should -Be $certificate.Subject
    }

    It 'meldet für die Datei, die nach dem Signieren geändert wurde, den Status HashMismatch' {
        $entry = Get-ReportEntry -File $changedFile
        $entry.Count | Should -Be 1 -Because "für $changedFile genau eine Zeile erwartet ist"
        "$($entry[0].Status)" | Should -Be 'HashMismatch'
    }

    It 'endet mit einem Fehler, wenn es den Ordner nicht gibt' {
        { Test-ModuleSignature -Path (Join-Path $TestDrive 'diesen Ordner gibt es nicht') -ErrorAction Stop } | Should -Throw
    }

    It 'liefert ohne -Thumbprint die Eigenschaft ExpectedSigner, leer' {
        $entry = Get-ReportEntry -File 'MeasurementTools.psd1'
        $entry.Count | Should -Be 1
        $entry[0].PSObject.Properties.Name | Should -Contain 'ExpectedSigner'
        foreach ($line in $report) {
            $null -eq $line.ExpectedSigner | Should -BeTrue -Because "ohne -Thumbprint nichts verglichen ist, auch nicht für $($line.File)"
        }
    }

    It 'meldet mit -Thumbprint Ihres Zertifikats ExpectedSigner $true für jede Datei, die Sie signiert haben' {
        $thumbprintFailure | Should -BeNullOrEmpty
        foreach ($file in $ownSignedFiles) {
            $entry = Get-ReportEntry -File $file -From $thumbprintReport
            $entry.Count | Should -Be 1 -Because "für $file genau eine Zeile erwartet ist"
            $entry[0].ExpectedSigner | Should -BeOfType [bool]
            $entry[0].ExpectedSigner | Should -BeTrue -Because "$file mit Ihrem Zertifikat signiert ist"
        }
    }

    It 'meldet mit -Thumbprint Ihres Zertifikats ExpectedSigner $false für eine Datei, die ein anderes Zertifikat signiert hat' {
        if (-not $foreignCertificate) {
            Set-ItResult -Skipped -Because "im Speicher Cert:\CurrentUser\My kein gültiges Zertifikat zum Signieren mit dem Betreff '$foreignSubject' liegt (README, Aufgabe A1, Schritt 4)"
        }
        $thumbprintFailure | Should -BeNullOrEmpty
        $entry = Get-ReportEntry -File $foreignFile -From $thumbprintReport
        $entry.Count | Should -Be 1 -Because "für $foreignFile genau eine Zeile erwartet ist"
        $entry[0].ExpectedSigner | Should -BeOfType [bool]
        $entry[0].ExpectedSigner | Should -BeFalse -Because "$foreignFile mit dem Zertifikat '$foreignSubject' signiert ist"
    }

    It 'meldet mit -Thumbprint ExpectedSigner $false für eine Datei ohne Signatur' {
        $thumbprintFailure | Should -BeNullOrEmpty
        $entry = Get-ReportEntry -File $formatFile -From $thumbprintReport
        $entry.Count | Should -Be 1
        $entry[0].ExpectedSigner | Should -BeOfType [bool]
        $entry[0].ExpectedSigner | Should -BeFalse -Because "$formatFile keine Signatur trägt"
    }
}

Describe 'Aufgabe A2: Anmeldedaten ablegen' {

    BeforeAll {
        $secret = 'Nur-ein-Testwert-123'
        $credential = Get-TestCredential -UserName 'svc-import' -Secret $secret

        # Ein Ablageordner, den es schon gibt. Der Name enthält ein Leerzeichen.
        $store = Join-Path $TestDrive 'ablage vorhanden'
        $null = New-Item -Path $store -ItemType Directory -Force
    }

    Context 'Ablegen und Lesen' {

        BeforeAll {
            $null = Save-ServiceCredential -Name 'ImportDienst' -Credential $credential -Path $store
            $storedFile = Join-Path $store 'ImportDienst.xml'
            $read = Get-ServiceCredential -Name 'ImportDienst' -Path $store
        }

        It 'legt die Anmeldedaten unter ImportDienst als Datei ImportDienst.xml im Ablageordner ab' {
            Test-Path -LiteralPath $storedFile -PathType Leaf | Should -BeTrue
        }

        It 'liest sie als PSCredential wieder: Benutzername und Passwort stimmen' {
            $read | Should -BeOfType ([System.Management.Automation.PSCredential])
            $read.UserName | Should -Be 'svc-import'
            $read.GetNetworkCredential().Password | Should -BeExactly $secret
        }

        It 'schreibt das Passwort nicht im Klartext in die Datei' {
            [System.IO.File]::ReadAllText($storedFile) | Should -Not -Match ([regex]::Escape($secret))
        }

        It 'ersetzt Anmeldedaten, die unter demselben Namen schon abgelegt sind' {
            $other = Get-TestCredential -UserName 'svc-archiv' -Secret 'Noch-ein-Testwert-456'
            $null = Save-ServiceCredential -Name 'Wechsel' -Credential $credential -Path $store
            $null = Save-ServiceCredential -Name 'Wechsel' -Credential $other -Path $store
            (Get-ServiceCredential -Name 'Wechsel' -Path $store).UserName | Should -Be 'svc-archiv'
        }

        It 'legt den Ablageordner an, wenn es ihn noch nicht gibt' {
            $newStore = Join-Path (Join-Path $TestDrive 'noch nicht da') 'ablage'
            $null = Save-ServiceCredential -Name 'ImportDienst' -Credential $credential -Path $newStore -ErrorAction Stop
            (Get-ServiceCredential -Name 'ImportDienst' -Path $newStore).UserName | Should -Be 'svc-import'
        }
    }

    Context 'Unter dem Namen ist nichts abgelegt' {

        BeforeAll {
            $missingOutput = $null
            $missingFailure = $null
            try {
                $missingOutput = Get-ServiceCredential -Name 'GibtEsNicht' -Path $store
            }
            catch {
                $missingFailure = $_
            }

            # Zum Vergleich: was Import-Clixml selbst zu dieser Datei meldet.
            $plainMissingMessage = $null
            try {
                $null = Import-Clixml -LiteralPath (Join-Path $store 'GibtEsNicht.xml') -ErrorAction Stop
            }
            catch {
                $plainMissingMessage = $_.Exception.Message
            }
        }

        It 'endet mit einem Fehler, den try und catch fangen, und gibt nichts aus' {
            $missingFailure | Should -Not -BeNullOrEmpty
            $missingOutput | Should -BeNullOrEmpty
        }

        It 'nennt im Fehler den Namen, in einer eigenen Meldung statt der von Import-Clixml' {
            $missingFailure | Should -Not -BeNullOrEmpty
            "$($missingFailure.Exception.Message)" | Should -Match 'GibtEsNicht'
            "$($missingFailure.Exception.Message)" | Should -Not -Be $plainMissingMessage
        }
    }

    Context 'Die abgelegte Datei lässt sich nicht entschlüsseln' -Skip:$notWindows {

        BeforeAll {
            # Eine echte Ablagedatei, deren geschützter Teil danach umgedreht
            # ist: gültige Zeichen, aber nicht mehr zu entschlüsseln.
            $brokenFile = Join-Path $store 'Unlesbar.xml'
            $credential | Export-Clixml -LiteralPath $brokenFile
            $xml = [System.IO.File]::ReadAllText($brokenFile)
            if ($xml -notmatch '(?<=<SS N="Password">)[0-9a-fA-F]+(?=</SS>)') {
                throw 'Die Prüfdatei hat nicht den erwarteten Aufbau.'
            }
            $protected = $Matches[0]
            $characters = $protected.ToCharArray()
            [array]::Reverse($characters)
            [System.IO.File]::WriteAllText($brokenFile, $xml.Replace($protected, (-join $characters)))

            # Zum Vergleich: was Import-Clixml selbst zu dieser Datei meldet.
            $plainBrokenMessage = $null
            try {
                $null = Import-Clixml -LiteralPath $brokenFile -ErrorAction Stop
            }
            catch {
                $plainBrokenMessage = $_.Exception.Message
            }
            if (-not $plainBrokenMessage) {
                throw 'Die Prüfdatei ließ sich wider Erwarten lesen.'
            }

            $brokenOutput = $null
            $brokenFailure = $null
            try {
                $brokenOutput = Get-ServiceCredential -Name 'Unlesbar' -Path $store
            }
            catch {
                $brokenFailure = $_
            }

            $missingFailure = $null
            try {
                $null = Get-ServiceCredential -Name 'GibtEsNicht' -Path $store
            }
            catch {
                $missingFailure = $_
            }
        }

        It 'endet mit einem Fehler, den try und catch fangen, und gibt nichts aus' {
            $brokenFailure | Should -Not -BeNullOrEmpty
            $brokenOutput | Should -BeNullOrEmpty
        }

        It 'nennt im Fehler den Namen, in einer eigenen Meldung statt der von Import-Clixml' {
            $brokenFailure | Should -Not -BeNullOrEmpty
            "$($brokenFailure.Exception.Message)" | Should -Match 'Unlesbar'
            "$($brokenFailure.Exception.Message)" | Should -Not -Be $plainBrokenMessage
        }

        It 'meldet diese Lage anders als einen Namen, unter dem nichts abgelegt ist' {
            $brokenFailure | Should -Not -BeNullOrEmpty
            $missingFailure | Should -Not -BeNullOrEmpty
            $brokenMessage = "$($brokenFailure.Exception.Message)" -replace 'Unlesbar', '<Name>'
            $missingMessage = "$($missingFailure.Exception.Message)" -replace 'GibtEsNicht', '<Name>'
            $brokenMessage | Should -Not -Be $missingMessage
        }
    }
}
