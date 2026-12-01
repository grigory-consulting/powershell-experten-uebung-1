# =============================================================================
# Block 14  Aufräumen nach Hälfte A
# =============================================================================
# Entfernt das Zertifikat der Vorführung samt privatem Schlüssel aus dem
# Speicher des Benutzers und, [ADMIN] in einer Sitzung mit Adminrechten, aus
# den beiden Speichern des Rechners. Ohne -DeleteKey bliebe der Schlüssel als
# Datei im Profil liegen. Der Arbeitsordner bleibt stehen, Block 26 löscht
# ihn am Ende.

# Sammelt die Speicher, in denen der Block nach dem Zertifikat sucht, zuerst den des Benutzers.
$stores = @('Cert:\CurrentUser\My')
# Hängt Root und TrustedPublisher des Rechners an die Liste an.
$stores += 'Cert:\LocalMachine\Root', 'Cert:\LocalMachine\TrustedPublisher'
# Geht die Speicher einzeln durch.
foreach ($store in $stores) {
    # Sucht im Speicher die Zertifikate mit dem Betreff der Vorführung und entfernt jedes.
    Get-ChildItem -Path $store | Where-Object { $_.Subject -eq 'CN=Kurs Signatur Vorfuehrung' } | ForEach-Object {
        # Unterscheidet den Speicher des Benutzers, in dem auch der private Schlüssel liegt.
        if ($store -eq 'Cert:\CurrentUser\My') {
            # Löscht das Zertifikat und mit -DeleteKey die Datei des privaten Schlüssels.
            Remove-Item -Path "$store\$($_.Thumbprint)" -DeleteKey
        }
        else {
            # Löscht in den Speichern des Rechners nur das Zertifikat, dort liegt kein
            # privater Schlüssel.
            Remove-Item -Path "$store\$($_.Thumbprint)"
        }
    }
    # Prüft je Speicher, ob noch ein Zertifikat mit dem Betreff der Vorführung darin liegt.
    '{0,-38} noch vorhanden: {1}' -f $store, [bool](Get-ChildItem -Path $store | Where-Object { $_.Subject -eq 'CN=Kurs Signatur Vorfuehrung' })
}
