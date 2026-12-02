#requires -Version 5.1
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$fixture = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ('ClipSqueeze safety ' + [guid]::NewGuid()))
try {
    . (Join-Path $root 'ClipSqueeze.ps1')
    $ClipSqueezeConfig.notifications.enabled = $false
    $ClipSqueezeConfig.output.directory = $fixture.FullName
    $ClipSqueezeConfig.output.suffix = '_safe'
    $ffmpeg = (Get-Command ffmpeg -CommandType Application | Select-Object -First 1).Path
    $inputPath = Join-Path $fixture.FullName 'input.mp4'
    & $ffmpeg -nostdin -hide_banner -loglevel error -f lavfi -i 'testsrc2=size=160x90:rate=24' -t 1 -c:v mpeg4 $inputPath
    if ($LASTEXITCODE) { throw 'Failed to create safety fixture.' }
    $inputHash = (Get-FileHash -LiteralPath $inputPath).Hash
    $largeLog = Join-Path $fixture.FullName 'large-error.log'
    [IO.File]::WriteAllText($largeLog, ('x' * 1MB) + "`nCannot load nvcuda.dll`n")
    $tail = Read-ClipSqueezeLogTail $largeLog
    if ($tail.Length -gt 65536 -or -not (Get-DicaErroConhecido $tail)) {
        throw 'Large error logs were not bounded or lost their diagnostic tail.'
    }

    # Installed applications must win over functions or aliases with the same name.
    & {
        function ffmpeg { throw 'A shadowing function was invoked.' }
        if (-not (Test-EncoderDisponivel 'libx265') -or (Test-EncoderDisponivel '265')) {
            throw 'Encoder availability did not use exact application encoder names.'
        }
        $parameters = Resolve-ParametrosComprimir cpu fast
        $null = Invoke-CompressaoVideo (Get-Item -LiteralPath $inputPath) $parameters -Force -Notificar:$false
    }
    $outputPath = Join-Path $fixture.FullName 'input_safe.mp4'
    if (-not (Test-ArquivoSaidaValido $outputPath).Valido) { throw 'Safe application invocation did not produce a video.' }

    # Force must preserve an existing destination when rate control overshoots.
    $outputHash = (Get-FileHash -LiteralPath $outputPath).Hash
    & {
        function Get-BitrateAlvo {
            param($duracaoSegundos, $limiteBytes)
            [pscustomobject]@{ BitrateVideoKbps = 5000; BitrateAudioKbps = 128; OrcamentoMB = 0 }
        }
        $parameters = Resolve-ParametrosComprimir cpu fast
        $parameters.LimiteBytes = 1
        try {
            $null = Invoke-CompressaoVideo (Get-Item -LiteralPath $inputPath) $parameters -Force -Notificar:$false
            throw 'Oversized output was published.'
        }
        catch {
            if ($_.Exception.Message -notlike '*excedeu o limite*') { throw }
        }
    }
    if ((Get-FileHash -LiteralPath $outputPath).Hash -ne $outputHash) { throw 'Oversized output replaced the existing video.' }

    $logJunction = Join-Path $fixture.FullName 'redirected logs'
    $null = New-Item -ItemType Junction -Path $logJunction -Target $fixture.FullName
    $originalPreset = $PerfisConfig.cpu.fast.preset
    try {
        $ClipSqueezeConfig.logging.keepErrorLogs = $true
        $ClipSqueezeConfig.logging.directory = $logJunction
        $PerfisConfig.cpu.fast.preset = 'invalid-preset'
        $parameters = Resolve-ParametrosComprimir cpu fast
        try {
            $null = Invoke-CompressaoVideo (Get-Item -LiteralPath $inputPath) $parameters -Force -Notificar:$false
            throw 'An invalid encoder preset unexpectedly succeeded.'
        }
        catch {
            if ($_.Exception.Message -notlike 'FFmpeg falhou*') { throw }
        }
        if (Test-Path -LiteralPath (Join-Path $fixture.FullName 'input_erro_compressao.log')) {
            throw 'Error logging wrote through a junction.'
        }
        if ((Get-FileHash -LiteralPath $outputPath).Hash -ne $outputHash) { throw 'Failed encoding replaced the existing output.' }
    }
    finally {
        $PerfisConfig.cpu.fast.preset = $originalPreset
        $ClipSqueezeConfig.logging.directory = $null
        [IO.Directory]::Delete($logJunction)
    }

    # A file can block without ever producing stdout; the timeout must still work.
    $pipeName = 'clipsqueeze-test-' + [guid]::NewGuid().ToString('N')
    $pipe = [IO.Pipes.NamedPipeServerStream]::new($pipeName, [IO.Pipes.PipeDirection]::InOut, 1,
        [IO.Pipes.PipeTransmissionMode]::Byte, [IO.Pipes.PipeOptions]::Asynchronous)
    try {
        $connection = $pipe.WaitForConnectionAsync()
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $data = Invoke-FfprobeJson @('-v', 'error', '-show_format', '-of', 'json', ('\\.\pipe\' + $pipeName)) -TimeoutMilliseconds 1000
        if ($data -or -not $connection.IsCompleted -or $timer.ElapsedMilliseconds -gt 5000) {
            throw 'FFprobe did not time out while blocked reading a file.'
        }
    }
    finally { $pipe.Dispose() }

    # A local playlist disguised as a video must not cause outbound connections.
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    try {
        $port = $listener.LocalEndpoint.Port
        $playlist = Join-Path $fixture.FullName 'network.mp4'
        [IO.File]::WriteAllText($playlist, "#EXTM3U`n#EXT-X-TARGETDURATION:1`n#EXTINF:1,`nhttp://127.0.0.1:$port/private.ts`n#EXT-X-ENDLIST`n")
        if (Invoke-FfprobeJson @('-v', 'error', '-show_format', '-of', 'json', $playlist) -TimeoutMilliseconds 1000) {
            throw 'FFprobe accepted a network playlist.'
        }
        if ($listener.Pending()) { throw 'FFprobe opened a nested network URL.' }
        $parameters = Resolve-ParametrosComprimir cpu fast
        $arguments = @(Build-FfmpegArgs $parameters $playlist '-')
        # Output options must precede the null output URL.
        $arguments = $arguments[0..($arguments.Count - 2)] + @('-f', 'null', '-')
        $process = Start-Process $ffmpeg -NoNewWindow -PassThru -ArgumentList (ConvertTo-WindowsArgumentLine $arguments) `
            -RedirectStandardError (Join-Path $fixture.FullName 'network-error.log')
        try {
            $null = $process.Handle
            if (-not $process.WaitForExit(5000)) { throw 'FFmpeg did not reject a network playlist promptly.' }
            if ($process.ExitCode -eq 0 -or $listener.Pending()) { throw 'FFmpeg opened a nested network URL.' }
        }
        finally {
            if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
            $process.Dispose()
        }
    }
    finally { $listener.Stop() }

    # The video probed for progress must also be the video actually encoded.
    $multiple = Join-Path $fixture.FullName 'multiple.mkv'
    & $ffmpeg -nostdin -hide_banner -loglevel error -f lavfi -i 'testsrc2=size=160x90:rate=24' `
        -f lavfi -i 'testsrc2=size=320x180:rate=24' -map 0:v -map 1:v -t 1 -c:v mpeg4 $multiple
    if ($LASTEXITCODE) { throw 'Failed to create multiple-stream fixture.' }
    $parameters = Resolve-ParametrosComprimir cpu fast
    $multipleOutput = Invoke-CompressaoVideo (Get-Item -LiteralPath $multiple) $parameters -Force -Notificar:$false
    $geometry = Invoke-FfprobeJson @('-v', 'error', '-select_streams', 'V:0', '-show_entries', 'stream=width,height', '-of', 'json', $multipleOutput)
    if (-not $geometry -or $geometry.streams[0].width -ne 160 -or $geometry.streams[0].height -ne 90) {
        throw 'Encoding selected a different video from the metadata probe.'
    }
    if ((Get-FileHash -LiteralPath $inputPath).Hash -ne $inputHash) { throw 'The source video was modified.' }
    if (Get-ChildItem -LiteralPath $fixture.FullName -Filter '.clipsqueeze-*') { throw 'Temporary output was not cleaned up.' }
    Write-Output 'Runtime safety tests passed.'
}
finally {
    Get-ChildItem -LiteralPath $fixture.FullName -File | Remove-Item -Force
    Remove-Item -LiteralPath $fixture.FullName
}
