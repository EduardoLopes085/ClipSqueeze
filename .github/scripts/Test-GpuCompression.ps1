#requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('amd', 'nvidia')][string]$Accelerator)

$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$fixture = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ('ClipSqueeze GPU ' + [guid]::NewGuid()))
try {
    . (Join-Path $root 'ClipSqueeze.ps1')
    $ClipSqueezeConfig.notifications.enabled = $false
    $ClipSqueezeConfig.output.directory = $fixture.FullName
    $inputPath = Join-Path $fixture.FullName 'input.mp4'
    $ffmpeg = (Get-Command ffmpeg -CommandType Application | Select-Object -First 1).Path
    & $ffmpeg -nostdin -hide_banner -loglevel error -f lavfi -i 'testsrc2=size=1280x720:rate=24' `
        -f lavfi -i 'sine=frequency=440:sample_rate=48000' -t 1 -c:v mpeg4 -c:a aac $inputPath
    if ($LASTEXITCODE) { throw 'Failed to create GPU fixture.' }
    $cases = foreach ($codec in @('hevc', 'h264', 'av1')) {
        foreach ($profile in @('fast', 'balanced', 'efficient', 'quality')) {
            @{ Codec = $codec; Profile = $profile; Limit = $null }
        }
        @{ Codec = $codec; Profile = 'balanced'; Limit = '0.3mb' }
    }
    foreach ($case in $cases) {
        $ClipSqueezeConfig.output.suffix = "_$($case.Codec)_$($case.Profile)_$($case.Limit)"
        $parameters = Resolve-ParametrosComprimir -acelerador $Accelerator -perfil $case.Profile -codec $case.Codec -limiteStr $case.Limit
        if (-not $parameters) { throw 'GPU parameters could not be resolved.' }
        try {
            $outputPath = Invoke-CompressaoVideo (Get-Item -LiteralPath $inputPath) $parameters -Force -Notificar:$false
        }
        catch {
            if (-not $case.Limit -or $_.Exception.Message -notlike '*excedeu o limite*') { throw }
            $expectedOutput = Join-Path $fixture.FullName ("input$($ClipSqueezeConfig.output.suffix).mp4")
            if (Test-Path -LiteralPath $expectedOutput) { throw 'Oversized GPU output was published.' }
            Write-Output "Passed: $Accelerator / $($case.Codec) / $($case.Profile) / oversized output rejected"
            continue
        }
        $data = Invoke-FfprobeJson @('-v', 'error', '-show_entries', 'stream=codec_name,codec_type,width,height:format=duration', '-of', 'json', $outputPath)
        $video = @($data.streams | Where-Object codec_type -eq 'video')
        $audio = @($data.streams | Where-Object codec_type -eq 'audio')
        if ($video.Count -ne 1 -or $video[0].codec_name -ne $case.Codec -or
            $video[0].width -ne 1280 -or $video[0].height -ne 720 -or $audio.Count -ne 1 -or
            [Math]::Abs([double]::Parse($data.format.duration, [Globalization.CultureInfo]::InvariantCulture) - 1) -gt 0.15) {
            throw "Unexpected GPU output for $($case.Codec)/$($case.Profile)."
        }
        if ($case.Limit -and (Get-Item -LiteralPath $outputPath).Length -gt 300000) { throw 'GPU output exceeded the limit.' }
        Write-Output "Passed: $Accelerator / $($case.Codec) / $($case.Profile) / $($case.Limit)"
    }
}
finally {
    Get-ChildItem -LiteralPath $fixture.FullName -File | Remove-Item -Force
    Remove-Item -LiteralPath $fixture.FullName
}
