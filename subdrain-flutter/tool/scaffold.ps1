param(
  [string]$Flutter = 'flutter',
  [switch]$IncludeIos,
  [switch]$Verify,
  [string]$GradlePath = ''
)
$ErrorActionPreference = 'Stop'
$sharedEnvironment = Join-Path $PSScriptRoot '../../scripts/mobile-env.ps1'
if (Test-Path -LiteralPath $sharedEnvironment) { . $sharedEnvironment }
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$templateRoot = Join-Path $projectRoot '.platform-template'
$platforms = if ($IncludeIos) { 'android,ios' } else { 'android' }
# Generate in an isolated directory so create never replaces the app or its tests.
& $Flutter create --platforms $platforms --org com.subdrain --project-name flutterapp --no-pub $templateRoot
if ($LASTEXITCODE -ne 0) { throw 'Flutter platform scaffold generation failed.' }
foreach ($platform in $platforms.Split(',')) {
  $destination = Join-Path $projectRoot $platform
  if (Test-Path -LiteralPath $destination) {
    Write-Host "$platform already exists; preserving it."
  } else {
    Copy-Item -LiteralPath (Join-Path $templateRoot $platform) -Destination $destination -Recurse
  }
}
$manifest = Join-Path $projectRoot 'android/app/src/main/AndroidManifest.xml'
if (Test-Path -LiteralPath $manifest) {
  $manifestText = [IO.File]::ReadAllText($manifest).Replace('android:label="flutterapp"', 'android:label="서브드레인 Flutter"')
  [IO.File]::WriteAllText($manifest, $manifestText, [Text.UTF8Encoding]::new($false))
}
$gradleProperties = Join-Path $projectRoot 'android/gradle.properties'
if (Test-Path -LiteralPath $gradleProperties) {
  $gradleText = [IO.File]::ReadAllText($gradleProperties).Replace('-Xmx8G -XX:MaxMetaspaceSize=4G', '-Xmx3G -XX:MaxMetaspaceSize=1G')
  [IO.File]::WriteAllText($gradleProperties, $gradleText, [Text.UTF8Encoding]::new($false))
  if ($gradleText -notmatch '(?m)^android.overridePathCheck=') {
    [IO.File]::AppendAllText($gradleProperties, "`nandroid.overridePathCheck=true`n", [Text.UTF8Encoding]::new($false))
  }
}
if ($gradleText -notmatch '(?m)^org.gradle.workers.max=') {
  [IO.File]::AppendAllText($gradleProperties, "`norg.gradle.workers.max=2`n", [Text.UTF8Encoding]::new($false))
}
if ($gradleText -notmatch '(?m)^kotlin.compiler.execution.strategy=') {
  [IO.File]::AppendAllText($gradleProperties, "`nkotlin.compiler.execution.strategy=in-process`n", [Text.UTF8Encoding]::new($false))
}
$sharedConfigurator = Join-Path $PSScriptRoot '../../scripts/configure-mobile.ps1'
if (Test-Path -LiteralPath $sharedConfigurator) { & $sharedConfigurator }
$appGradle = Join-Path $projectRoot 'android/app/build.gradle.kts'
if (Test-Path -LiteralPath $appGradle) {
  $appGradleText = [IO.File]::ReadAllText($appGradle).Replace('ndkVersion = flutter.ndkVersion', 'ndkVersion = "28.2.13676358"')
  [IO.File]::WriteAllText($appGradle, $appGradleText, [Text.UTF8Encoding]::new($false))
}
$wrapperProperties = Join-Path $projectRoot 'android/gradle/wrapper/gradle-wrapper.properties'
if (Test-Path -LiteralPath $wrapperProperties) {
  $wrapperText = [IO.File]::ReadAllText($wrapperProperties).Replace('gradle-9.3.1-all.zip', 'gradle-9.4.1-bin.zip')
  [IO.File]::WriteAllText($wrapperProperties, $wrapperText, [Text.UTF8Encoding]::new($false))
}
$metadata = Join-Path $projectRoot '.metadata'
if (-not (Test-Path -LiteralPath $metadata)) {
  Copy-Item -LiteralPath (Join-Path $templateRoot '.metadata') -Destination $metadata
}
# org + generated project name yields com.subdrain.flutterapp in native shells.
# Our pubspec remains subdrain_flutter so Dart imports and app code stay stable.
Push-Location -LiteralPath $projectRoot
try {
  & $Flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency resolution failed.' }
  if ($Verify) {
    & $Flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'Flutter analyze failed.' }
    & $Flutter test --concurrency=1
    if ($LASTEXITCODE -ne 0) { throw 'Flutter tests failed.' }
    if ($GradlePath) {
      & $GradlePath -p (Join-Path $projectRoot 'android') :app:assembleDebug --no-daemon --max-workers=2 '-Ptarget-platform=android-arm,android-arm64,android-x64' '-Ptarget=lib/main.dart'
    } else {
      & $Flutter build apk --debug
    }
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Android build failed.' }
  }
} finally { Pop-Location }
