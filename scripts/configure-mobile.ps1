# Update machine-local SDK/JDK references without changing app source or data.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'mobile-env.ps1')

function Set-MobileProperty([string]$File, [string]$Key, [string]$Value) {
  $propertyValue = -join ($Value.Replace('\', '/').ToCharArray() | ForEach-Object {
    if ([int]$_ -gt 127) { '\u{0:x4}' -f [int]$_ } else { [string]$_ }
  })
  $content = if (Test-Path -LiteralPath $File) { [IO.File]::ReadAllText($File) } else { '' }
  $propertyPattern = '(?m)^' + [regex]::Escape($Key) + '=.*$'
  if ([regex]::IsMatch($content, $propertyPattern)) {
    $content = [regex]::Replace($content, $propertyPattern, [Text.RegularExpressions.MatchEvaluator]{
      param($match)
      "$Key=$propertyValue"
    })
  } else {
    $content = $content.TrimEnd() + "`n$Key=$propertyValue`n"
  }
  [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($File)) | Out-Null
  [IO.File]::WriteAllText($File, $content, [Text.UTF8Encoding]::new($false))
}

foreach ($androidFolder in @('subdrain-flutter/android')) {
  $androidRoot = Join-Path $mobileProjectRoot $androidFolder
  if (-not (Test-Path -LiteralPath $androidRoot)) { continue }
  Set-MobileProperty (Join-Path $androidRoot 'local.properties') 'sdk.dir' $env:ANDROID_HOME
  Set-MobileProperty (Join-Path $androidRoot '.gradle/config.properties') 'java.home' $env:JAVA_HOME
  if ($androidFolder -eq 'subdrain-flutter/android') {
    Set-MobileProperty (Join-Path $androidRoot 'local.properties') 'flutter.sdk' $env:FLUTTER_ROOT
  }
  Write-Output "Configured: $androidFolder"
}
