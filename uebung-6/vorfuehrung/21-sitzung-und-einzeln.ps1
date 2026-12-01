# =============================================================================
# Block 21  Zwei Aufrufe: in der Sitzung und einzeln
# =============================================================================
# Der erste Aufruf setzt auf dem Server eine Variable auf 41, der zweite gibt
# sie plus 1 aus. Einmal laufen beide Aufrufe in der Sitzung aus Block 20,
# einmal als zwei Einzelaufrufe mit -HostName.

# Holt die Sitzung zu imp-nord-01 aus Block 20.
$nord = Get-PSSession -Name nord

# Setzt in der Sitzung aus Block 20 die Variable $counter auf 41.
Invoke-Command -Session $nord -ScriptBlock { $counter = 41 }
# Gibt $counter plus 1 aus einem zweiten Aufruf in derselben Sitzung aus.
"Zwei Aufrufe in der Sitzung: $(Invoke-Command -Session $nord -ScriptBlock { $counter + 1 })"

# Setzt $counter auf 41, diesmal in einem Einzelaufruf mit -HostName statt -Session.
Invoke-Command -HostName 'imp-nord-01' -ScriptBlock { $counter = 41 }
# Gibt $counter plus 1 aus einem zweiten Einzelaufruf mit -HostName aus.
"Zwei Einzelaufrufe:          $(Invoke-Command -HostName 'imp-nord-01' -ScriptBlock { $counter + 1 })"
