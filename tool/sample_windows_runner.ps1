# Samples the Windows runner's load beside a test step, so a runner-wide stall
# shows its cause in the uploaded CSV: CPU, disk write latency and queue, free
# memory, the top processes, and whether Defender scans in real time.
#
# Runs until the test step stops it. Every failure is swallowed: the sampler
# must never fail or slow the tests it watches.
param(
  [Parameter(Mandatory = $true)] [string] $Out,
  [int] $IntervalSeconds = 2
)

$ErrorActionPreference = 'SilentlyContinue'
$counters = @(
  '\Processor(_Total)\% Processor Time',
  '\PhysicalDisk(_Total)\Avg. Disk sec/Write',
  '\PhysicalDisk(_Total)\Current Disk Queue Length',
  '\Memory\Available MBytes'
)
$topCount = 5

$defender = (Get-MpComputerStatus).RealTimeProtectionEnabled
"# RealTimeProtectionEnabled: $defender" | Out-File -FilePath $Out -Encoding utf8
'time,cpu_percent,disk_sec_per_write,disk_queue,available_mb,top_processes_by_cpu_seconds' |
  Out-File -FilePath $Out -Encoding utf8 -Append

while ($true) {
  $values = (Get-Counter -Counter $counters -SampleInterval 1 -MaxSamples 1).CounterSamples |
    ForEach-Object { [math]::Round($_.CookedValue, 4) }
  $top = (Get-Process | Sort-Object CPU -Descending | Select-Object -First $topCount |
      ForEach-Object { '{0}:{1:N0}' -f $_.ProcessName, $_.CPU }) -join ' '
  $time = (Get-Date).ToUniversalTime().ToString('HH:mm:ss')
  "$time,$($values -join ','),$top" | Out-File -FilePath $Out -Encoding utf8 -Append
  Start-Sleep -Seconds ([math]::Max(0, $IntervalSeconds - 1))
}
