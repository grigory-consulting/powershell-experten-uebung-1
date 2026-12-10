#.\New-CourseData.ps1 -Force
Import-Module .\start\MeasurementTools -Force

$servers = Import-Csv .\daten\server.csv -Delimiter ";"
$servers | Format-Table
#$servers | Get-ImportServiceOverview -ThrottleLimit 8 | Format-Table 

#Measure-Command { $servers | Get-ImportServiceOverview -ThrottleLimit 8 -ErrorAction SilentlyContinue} |
#    Select-Object TotalSeconds

