# =============================================================================
# Block 12  Sprachmodus ConstrainedLanguage
# =============================================================================
# Eine zweite PowerShell schaltet ihren Sprachmodus auf ConstrainedLanguage
# und versucht danach sechs Dinge: eine Methode an einem .NET-Typ, Add-Type,
# New-Object, [pscustomobject], ein Cmdlet und das Zurückschalten.

# Wechselt in den Arbeitsordner der Hälfte A.
Set-Location -Path $HOME\kurs-signatur

# Hält den Text des Skripts für die zweite PowerShell als Here-String in einfachen
# Anführungszeichen, ohne Ersetzung von Variablen.
$languageModeScript = @'
"vorher:  $($ExecutionContext.SessionState.LanguageMode)"
$ExecutionContext.SessionState.LanguageMode = 'ConstrainedLanguage'
"nachher: $($ExecutionContext.SessionState.LanguageMode)"
try { [System.IO.File]::Exists('C:\Windows\win.ini') } catch { "Methode an .NET-Typ: $($_.Exception.Message)" }
try { Add-Type -TypeDefinition 'public class K6 { }' } catch { "Add-Type: $($_.Exception.Message)" }
try { New-Object System.Net.WebClient } catch { "New-Object: $($_.Exception.Message)" }
try { [pscustomobject]@{ A = 1 } | Out-String } catch { "pscustomobject: $($_.Exception.Message)" }
"Cmdlets laufen: $((Get-ChildItem C:\Windows\win.ini).Name)"
try { $ExecutionContext.SessionState.LanguageMode = 'FullLanguage' } catch { "zurückschalten: $($_.Exception.Message)" }
'@
# Schreibt den Text als sprachmodus.ps1 in den Arbeitsordner.
Set-Content -LiteralPath (Join-Path $PWD 'sprachmodus.ps1') -Value $languageModeScript -Encoding utf8
# Startet das Skript unter Bypass in einer zweiten PowerShell, die ihren Modus selbst
# umschaltet.
pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -File .\sprachmodus.ps1 2>&1 | ForEach-Object { "  $_" }
# Gibt den Exitcode der Kind-Shell aus.
"  (Exitcode $LASTEXITCODE)"
