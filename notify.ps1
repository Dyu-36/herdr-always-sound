if (Test-Path Env:HERDR_DISABLE_SOUND) { return }
$data = ($env:HERDR_PLUGIN_EVENT_JSON | ConvertFrom-Json).data
if ($data.agent_status -notin 'idle', 'done', 'blocked') { return }

# Herdr reports a viewed completion as idle. Startup and session changes are
# idle too, but only an actual completed turn has a completion sequence.
# A pane can close before the hook runs. Windows PowerShell treats redirected
# stderr as a terminating error under Stop, so check the exit code first.
$json = & $env:HERDR_BIN_PATH agent get $data.pane_id 2>$null
if ($LASTEXITCODE -ne 0) { return }
$ErrorActionPreference = 'Stop'
$agent = ($json | ConvertFrom-Json).result.agent
if ($data.agent_status -eq 'blocked') {
    if ($agent.agent_status -ne 'blocked') { return }
    $sound = 'request'
} else {
    if (!$agent.completion_seq -or $agent.completion_seq -ne $agent.state_change_seq) { return }
    $sound = 'done'
}

# Title changes can re-emit a status. Hooks run concurrently, so claim this
# transition once per terminal. The sequence counter resets on server restart.
$id = $agent.terminal_id
if ($id -notmatch '^[a-zA-Z0-9_-]+$') { return }
$stamp = [IO.File]::GetLastWriteTimeUtc($env:HERDR_SOCKET_PATH).Ticks
$key = "$stamp/$($agent.state_change_seq)"
$last = Join-Path $env:HERDR_PLUGIN_STATE_DIR "$id.last"
$mutex = [Threading.Mutex]::new($false, "Local\HerdrAlwaysSound-$id")
try {
    try { $locked = $mutex.WaitOne(3000) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Could not lock notification state' }
    if ([IO.File]::Exists($last) -and [IO.File]::ReadAllText($last) -eq $key) { return }
    [IO.File]::WriteAllText($last, $key)
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}

# Adapted from Herdr v0.9.5, src/sound.rs (Apache-2.0), to play bundled
# files and log the result. Wait for MediaEnded rather than guessing how
# long the device takes to start.
Add-Type -AssemblyName PresentationCore, WindowsBase
$player = [System.Windows.Media.MediaPlayer]::new()
$frame = [System.Windows.Threading.DispatcherFrame]::new()
$timer = [System.Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromSeconds(15)
$script:failure = 'Sound playback timed out'
$player.add_MediaOpened({ $player.Play() })
$player.add_MediaEnded({ $script:failure = $null; $frame.Continue = $false })
$player.add_MediaFailed({ param($sender, $e) $script:failure = $e.ErrorException; $frame.Continue = $false })
$timer.add_Tick({ $frame.Continue = $false })
try {
    $player.Open([Uri]::new((Join-Path $PSScriptRoot "sounds\$sound.mp3")))
    $timer.Start()
    [System.Windows.Threading.Dispatcher]::PushFrame($frame)
} finally {
    $timer.Stop()
    $player.Close()
}
if ($script:failure) { throw $script:failure }
"played $sound $($data.pane_id) #$($agent.state_change_seq)"
