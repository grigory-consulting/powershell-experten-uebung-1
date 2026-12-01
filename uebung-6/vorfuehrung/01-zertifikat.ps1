# =============================================================================
# Block 01  Ein Zertifikat zum Signieren anlegen
# =============================================================================
# New-SelfSignedCertificate legt im Speicher des Benutzers ein Zertifikat für
# die Verwendung "Code Signing" an, gültig für zwei Monate. Die Zeilen zeigen,
# was im Zertifikat steht. Reste eines früheren Laufs verschwinden vorher.

# Legt den Arbeitsordner der Hälfte A an, falls er fehlt.
$null = New-Item -ItemType Directory -Path $HOME\kurs-signatur -Force
# Wechselt in den Arbeitsordner.
Set-Location -Path $HOME\kurs-signatur

# Sucht im Speicher des Benutzers Zertifikate mit dem Betreff der Vorführung und löscht sie
# mit -DeleteKey samt der Datei des privaten Schlüssels.
Get-ChildItem -Path Cert:\CurrentUser\My |
    Where-Object { $_.Subject -eq 'CN=Kurs Signatur Vorfuehrung' } |
    ForEach-Object { Remove-Item -Path "Cert:\CurrentUser\My\$($_.Thumbprint)" -DeleteKey }

# Legt das Zertifikat an: -Type CodeSigningCert setzt die Verwendung Code Signing, -NotAfter
# das Ablaufdatum.
$certificate = New-SelfSignedCertificate -Type CodeSigningCert -Subject 'CN=Kurs Signatur Vorfuehrung' -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddMonths(2)

# Gibt den .NET-Typ aus, den New-SelfSignedCertificate zurückgibt.
"Typ:                 $($certificate.GetType().FullName)"
# Gibt den Betreff aus, also den Inhaber des Zertifikats.
"Betreff:             $($certificate.Subject)"
# Gibt den Aussteller aus, der das Zertifikat unterschrieben hat.
"Aussteller:          $($certificate.Issuer)"
# Zeigt, ob zum Zertifikat ein privater Schlüssel im Speicher liegt.
"Privater Schlüssel:  $($certificate.HasPrivateKey)"
# Listet die erweiterten Schlüsselverwendungen, durch Semikolon getrennt.
"Verwendung:          $($certificate.EnhancedKeyUsageList -join '; ')"
# Gibt Verfahren und Länge des öffentlichen Schlüssels aus.
"Schlüssel:           $($certificate.PublicKey.Oid.FriendlyName) $($certificate.PublicKey.Key.KeySize)"
# Gibt das Verfahren aus, mit dem der Aussteller das Zertifikat signiert hat.
"Signaturalgorithmus: $($certificate.SignatureAlgorithm.FriendlyName)"
# Berechnet die Tage bis NotAfter; [int] rundet sie auf eine ganze Zahl.
"Gültig für Tage:     $([int]($certificate.NotAfter - (Get-Date)).TotalDays)"
# Prüft über das Laufwerk Cert:, ob der Fingerabdruck im Speicher des Benutzers steht.
"Im Speicher:         $(Test-Path -LiteralPath "Cert:\CurrentUser\My\$($certificate.Thumbprint)")"
