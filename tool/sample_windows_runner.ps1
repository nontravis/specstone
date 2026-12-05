# Samples the Windows runner's load beside a test step, so a runner-wide stall
# shows its cause in the uploaded CSV: CPU, disk write latency and queue (in
# total, then per physical drive), free memory, the top processes, and whether
# Defender scans in real time.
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
$driveCounters = [ordered]@{
  'write_sec' = '\PhysicalDisk(*)\Avg. Disk sec/Write'
  'queue'     = '\PhysicalDisk(*)\Current Disk Queue Length'
}
$topCount = 5

# One window for every counter, so the total and per-drive values describe the
# same second and the loop sleeps IntervalSeconds - 1 after it.
function Get-Samples {
  (Get-Counter -Counter ($counters + $driveCounters.Values) -SampleInterval 1 -MaxSamples 1).CounterSamples
}

# Returns the cooked value of the sample whose path ends with the counter path.
function Get-Value($samples, $counter) {
  $sample = $samples | Where-Object { $_.Path -like "*$counter" } | Select-Object -First 1
  if ($sample) { [math]::Round($sample.CookedValue, 4) } else { '' }
}

# Maps "<counter>_<drive instance>" to its value, for every drive but _Total.
function Get-DriveValues($samples) {
  $values = [ordered]@{}
  foreach ($name in $driveCounters.Keys) {
    $drives = $samples |
      Where-Object { $_.Path -like "*$($driveCounters[$name])" -and $_.InstanceName -ne '_total' }
    foreach ($sample in $drives) {
      $values["${name}_$($sample.InstanceName)"] = [math]::Round($sample.CookedValue, 4)
    }
  }
  $values
}

$defender = (Get-MpComputerStatus).RealTimeProtectionEnabled
"# RealTimeProtectionEnabled: $defender" | Out-File -FilePath $Out -Encoding utf8
$driveColumns = @((Get-DriveValues (Get-Samples)).Keys)
(@('time', 'cpu_percent', 'disk_sec_per_write', 'disk_queue', 'available_mb') + $driveColumns +
  'top_processes_by_cpu_seconds') -join ',' |
  Out-File -FilePath $Out -Encoding utf8 -Append

while ($true) {
  $samples = Get-Samples
  $values = $counters | ForEach-Object { Get-Value $samples $_ }
  $drives = Get-DriveValues $samples
  $driveValues = $driveColumns | ForEach-Object { $drives[$_] }
  $top = (Get-Process | Sort-Object CPU -Descending | Select-Object -First $topCount |
      ForEach-Object { '{0}:{1:N0}' -f $_.ProcessName, $_.CPU }) -join ' '
  $time = (Get-Date).ToUniversalTime().ToString('HH:mm:ss')
  "$time,$(($values + $driveValues) -join ','),$top" | Out-File -FilePath $Out -Encoding utf8 -Append
  Start-Sleep -Seconds ([math]::Max(0, $IntervalSeconds - 1))
}
