# Dot-source this file from any app folder: . ../scripts/mobile-env.ps1
$mobileProjectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$mobileNode = Get-Command node -ErrorAction SilentlyContinue
if ($mobileNode) {
  # Resolve legacy profile links to the same physical folder, without moving files.
  $mobileLocationJson = & $mobileNode.Source -e 'const fs=require("node:fs"); process.stdout.write(JSON.stringify({root:fs.realpathSync.native(process.argv[1]),cwd:fs.realpathSync.native(process.cwd())}));' $mobileProjectRoot
  if ($LASTEXITCODE -eq 0) {
    $mobileLocations = $mobileLocationJson | ConvertFrom-Json
    $mobileProjectRoot = $mobileLocations.root
    if ($mobileLocations.cwd.StartsWith($mobileProjectRoot, [StringComparison]::OrdinalIgnoreCase) -and
        $PWD.Path -ne $mobileLocations.cwd) {
      Set-Location -LiteralPath $mobileLocations.cwd
    }
  }
}
$mobileSdk = Join-Path $env:USERPROFILE 'AppData/Local/Android/Sdk'
$mobileJdk = Join-Path $env:USERPROFILE '.jdks/jbr-21.0.11'
if (-not (Test-Path -LiteralPath (Join-Path $mobileSdk 'platform-tools/adb.exe'))) {
  throw 'Android SDK not found under the current Windows user profile.'
}
if (-not (Test-Path -LiteralPath (Join-Path $mobileJdk 'bin/java.exe'))) {
  throw 'Java 21 not found under the current Windows user profile.'
}
$env:ANDROID_HOME = [IO.Path]::GetFullPath($mobileSdk)
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:JAVA_HOME = [IO.Path]::GetFullPath($mobileJdk)
$env:GRADLE_USER_HOME = Join-Path $env:USERPROFILE '.gradle'
$env:FLUTTER_ROOT = Join-Path $mobileProjectRoot '.tools/flutter'
$env:PUB_CACHE = Join-Path $mobileProjectRoot '.tools/pub-cache'
$mobileToolBins = @(
  (Join-Path $env:JAVA_HOME 'bin'),
  (Join-Path $env:ANDROID_HOME 'platform-tools'),
  (Join-Path $env:FLUTTER_ROOT 'bin')
) | Where-Object { Test-Path -LiteralPath $_ }
$env:Path = (@($mobileToolBins) + ($env:Path -split ';' | Where-Object {
  $_ -and $_ -notin $mobileToolBins
})) -join ';'
# APPDATA, LOCALAPPDATA and CI remain controlled by the caller.
