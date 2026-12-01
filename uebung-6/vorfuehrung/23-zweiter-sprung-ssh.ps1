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

# Holt die Sitzung zu imp-nord-01 aus Block 20.
$nord = Get-PSSession -Name nord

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
