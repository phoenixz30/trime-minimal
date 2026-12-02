# SPDX-License-Identifier: MIT
param(
    [Parameter(Mandatory)][string] $TrimeSource,
    [Parameter(Mandatory)][string] $SherpaAar,
    [Parameter(Mandatory)][string] $ZipformerSource,
    [Parameter(Mandatory)][string] $PunctuationSource,
    [Parameter(Mandatory)][string] $SherpaLicense,
    [Parameter(Mandatory)][string] $Output,
    [string] $DictionarySource = (Join-Path $PSScriptRoot '../.runtime/release-upstream'),
    [switch] $Release,
    [string] $SigningKeystore
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$source = (Resolve-Path -LiteralPath $TrimeSource).Path
$aar = (Resolve-Path -LiteralPath $SherpaAar).Path
$model = (Resolve-Path -LiteralPath $ZipformerSource).Path
$punctuation = (Resolve-Path -LiteralPath $PunctuationSource).Path
$license = (Resolve-Path -LiteralPath $SherpaLicense).Path
$outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
$patch = Join-Path $PSScriptRoot 'trime_minimal.patch'
$variant = if ($Release) { 'Release' } else { 'Debug' }
if ($Release) {
    if (!$SigningKeystore -or !$env:TRIME_RELEASE_STORE_PASSWORD) {
        throw 'Release requires -SigningKeystore and TRIME_RELEASE_STORE_PASSWORD'
    }
    $SigningKeystore = (Resolve-Path -LiteralPath $SigningKeystore).Path
}

if ((& git -C $source rev-parse HEAD) -ne 'b5cad1a49095a3652e9188982de400ca3a653f37') {
    throw 'Expected upstream Trime v3.3.13'
}
if ((Get-FileHash -LiteralPath $aar).Hash -ine '7744a3a8f08f017d59c2d8ed8d9b700345561f5abe9f4e06dc6eaef3a0b977b4') {
    throw 'Expected the Sherpa-ONNX 2.0.3 static ONNX Runtime AAR'
}
if ((Get-FileHash -LiteralPath $license).Hash -ine 'cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30') {
    throw 'Expected the upstream Apache 2.0 license'
}
$voiceInputs = @{
    'zipformer/encoder.int8.onnx' = @((Join-Path $model 'encoder-epoch-99-avg-1.int8.onnx'), 'db6f51551762e40e549166fe041ea3e45464370b595e9ad23f06478ec3794fbb')
    'zipformer/decoder.onnx' = @((Join-Path $model 'decoder-epoch-99-avg-1.onnx'), '89be509a83175261695bdef5fd1c7b9ab1129a663d1284e7ba9f8507b21e0906')
    'zipformer/joiner.int8.onnx' = @((Join-Path $model 'joiner-epoch-99-avg-1.int8.onnx'), 'bdda356d6f9b8c2d7cee9ee0e26075fa537490f7fd06520be408d287073667b9')
    'zipformer/tokens.txt' = @((Join-Path $model 'tokens.txt'), 'a8e0e4ec53810e433789b54a5c0134a7eaa2ffca595a6334d54c00da858841d3')
    'punctuation/zh-en.int8.onnx' = @((Join-Path $punctuation 'zh-en.int8.onnx'), '65a3fb9f5ad7bfb96bf69e0dc4481df97f6ee60513c1d94ce981ba6effd524b1')
    'punctuation/en.int8.onnx' = @((Join-Path $punctuation 'en.int8.onnx'), '9d611f445fe4a46186080fe161be6059d87d72eb88d3a8cb00c1a06e83a6067e')
    'punctuation/en.vocab' = @((Join-Path $punctuation 'en.vocab'), 'e118b7ad88c54db562517df49e1cffd4836d166c34fb190fd311d7f34eb238f5')
}
& git -C $source apply --check --reverse $patch 2>$null
if ($LASTEXITCODE -ne 0) {
    & git -C $source apply $patch
    if ($LASTEXITCODE -ne 0) { throw 'Could not apply Trime minimal patch' }
}

$assets = Join-Path $source 'app/src/main/assets'
$zipformerAssets = Join-Path $assets 'zipformer'
$punctuationAssets = Join-Path $assets 'punctuation'
$libraries = Join-Path $source 'app/libs'
New-Item -ItemType Directory -Force $zipformerAssets, $punctuationAssets, $libraries | Out-Null
foreach ($name in $voiceInputs.Keys) {
    $file, $expected = $voiceInputs[$name]
    if ((Get-FileHash -LiteralPath $file).Hash -ine $expected) {
        throw "Voice asset SHA-256 mismatch: $name"
    }
    Copy-Item -LiteralPath $file -Destination (Join-Path $assets $name)
}
Copy-Item -LiteralPath $aar -Destination (Join-Path $libraries 'sherpa-onnx.aar')
Copy-Item -LiteralPath $license -Destination (Join-Path $zipformerAssets 'LICENSE.txt')
Copy-Item -LiteralPath $license -Destination (Join-Path $punctuationAssets 'LICENSE.txt')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'trime-assets/punctuation-NOTICE.txt') -Destination (Join-Path $punctuationAssets 'NOTICE.txt')
foreach ($name in @('ggml-base-q5_1.bin', 'whisper-base-q5_1.layout', 'Whisper-LICENSE.txt')) {
    $obsolete = Join-Path $assets $name
    if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete }
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'trime-assets/minimal-english.tsv') -Destination $assets
& python (Join-Path $PSScriptRoot 'stage_trime_rime.py') (Join-Path $assets 'shared') $DictionarySource
if ($LASTEXITCODE -ne 0) { throw 'Could not stage the built-in Rime profile' }

$originalBuildAbi = $env:BUILD_ABI
$signingPassword = $env:TRIME_RELEASE_STORE_PASSWORD
$linkPlaceholders = @{}
Push-Location $source
try {
    # A Windows Git checkout can store symlinks as text files containing their targets.
    foreach ($entry in (& git ls-files -s app/src/main/assets/shared)) {
        if ($entry -notmatch '^120000 [a-f0-9]+ 0\t(app/src/main/assets/shared/[^/]+)$') { continue }
        $path = (Get-Item -LiteralPath $Matches[1])
        if ($path.LinkType -eq 'SymbolicLink') { continue }
        $placeholder = [System.IO.File]::ReadAllBytes($path.FullName)
        $target = [System.Text.Encoding]::UTF8.GetString($placeholder).Trim()
        if ($target -notmatch '^\.\./\.\./\.\./\.\./data/rime/[-\w.]+/[-\w.]+$') { continue }
        $resolved = (Resolve-Path -LiteralPath (Join-Path $path.DirectoryName $target)).Path
        $linkPlaceholders[$path.FullName] = $placeholder
        [System.IO.File]::WriteAllBytes($path.FullName, [System.IO.File]::ReadAllBytes($resolved))
    }
    $env:BUILD_ABI = 'arm64-v8a'
    $env:TRIME_RELEASE_STORE_PASSWORD = $null
    & .\gradlew.bat '-Pandroid.overridePathCheck=true' ':app:testDebugUnitTest' (':app:assemble{0}' -f $variant)
    if ($LASTEXITCODE -ne 0) { throw 'Android build or unit test failed' }
} finally {
    foreach ($path in $linkPlaceholders.Keys) {
        [System.IO.File]::WriteAllBytes($path, $linkPlaceholders[$path])
    }
    $env:BUILD_ABI = $originalBuildAbi
    $env:TRIME_RELEASE_STORE_PASSWORD = $signingPassword
    Pop-Location
}
$apkDir = Join-Path $source "app/build/outputs/apk/$($variant.ToLowerInvariant())"
$metadata = Get-Content -LiteralPath (Join-Path $apkDir 'output-metadata.json') -Raw | ConvertFrom-Json
$outputs = @($metadata.elements | Where-Object {
    $_.filters | Where-Object { $_.filterType -eq 'ABI' -and $_.value -eq 'arm64-v8a' }
})
if ($outputs.Count -ne 1) { throw 'Expected exactly one arm64-v8a APK' }
$apk = Get-Item -LiteralPath (Join-Path $apkDir $outputs[0].outputFile)
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (!$sdk) { throw 'Set ANDROID_HOME for APK verification' }
$aapt = Join-Path $sdk 'build-tools/37.0.0/aapt2.exe'
$signer = Join-Path $sdk 'build-tools/37.0.0/apksigner.bat'
if ($Release) {
    if (!$apk.Name.EndsWith('-unsigned.apk')) { throw 'Release build must be unsigned before local signing' }
    $signed = Join-Path $apkDir 'trime-minimal-arm64-signed.apk'
    $signInputs = @('sign', '--ks', $SigningKeystore, '--ks-type', 'PKCS12',
        '--ks-key-alias', 'trime-minimal-release', '--ks-pass', 'env:TRIME_RELEASE_STORE_PASSWORD',
        '--key-pass', 'env:TRIME_RELEASE_STORE_PASSWORD', '--out', $signed, $apk.FullName)
    & $signer @signInputs
    if ($LASTEXITCODE -ne 0) { throw 'Release APK signing failed' }
    $apk = Get-Item -LiteralPath $signed
    $badging = & $aapt dump badging $apk.FullName
    if ($LASTEXITCODE -ne 0 -or ($badging -match '^application-debuggable')) {
        throw 'Release APK must be non-debuggable'
    }
}
& $signer verify $apk.FullName
if ($LASTEXITCODE -ne 0) { throw 'APK signature did not pass verification' }
$permissions = & $aapt dump permissions $apk.FullName
if ($LASTEXITCODE -ne 0 -or ($permissions -match 'android.permission.INTERNET') -or
    -not ($permissions -match 'android.permission.RECORD_AUDIO') -or
    -not ($permissions -match 'com\.osfans\.trime\.minimal')) {
    throw 'APK manifest did not pass validation'
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($apk.FullName)
try {
    $themes = @($zip.Entries.FullName -match '^assets/shared/[^/]*trime\.yaml$')
    if ($themes.Count -ne 1 -or $themes[0] -ne 'assets/shared/mobile_mint.trime.yaml') {
        throw 'Expected the minimal theme to be the only built-in theme'
    }
    foreach ($entry in @('assets/minimal-english.tsv', 'assets/zipformer/LICENSE.txt',
        'assets/punctuation/LICENSE.txt', 'assets/punctuation/NOTICE.txt',
        'lib/arm64-v8a/libsherpa-onnx-jni.so',
        'assets/shared/mobile_mint.trime.yaml', 'assets/shared/wubi86_mobile.schema.yaml',
        'assets/shared/wubi86_jidian.dict.yaml', 'assets/shared/flypy_aux.schema.yaml',
        'assets/shared/pinyin_simp.dict.yaml', 'assets/shared/lua/wubi86_mobile.lua')) {
        if (!$zip.GetEntry($entry)) { throw "Missing APK entry: $entry" }
    }
    if ($zip.GetEntry('assets/ggml-base-q5_1.bin') -or $zip.GetEntry('lib/arm64-v8a/libminimal_speech.so')) {
        throw 'APK contains the retired speech engine'
    }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        foreach ($name in $voiceInputs.Keys) {
            $entry = $zip.GetEntry("assets/$name")
            if (!$entry) { throw "Missing APK voice asset: $name" }
            $asset = $entry.Open()
            try {
                $hash = [System.BitConverter]::ToString($sha.ComputeHash($asset)).Replace('-', '')
                if ($hash -ine $voiceInputs[$name][1]) { throw "Invalid voice asset in APK: $name" }
            } finally {
                $asset.Dispose()
            }
        }
    } finally {
        $sha.Dispose()
    }
} finally {
    $zip.Dispose()
}
New-Item -ItemType Directory -Force $outputPath | Out-Null
Copy-Item -LiteralPath $apk.FullName -Destination (Join-Path $outputPath 'trime-minimal-arm64.apk')
Copy-Item -LiteralPath (Join-Path $root 'android/mobile_mint.trime.yaml') -Destination $outputPath
