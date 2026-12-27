function ConvertTo-WslPath([string]$WinPath) {
    $p = $WinPath -replace '\\', '/'
    if ($p -match '^([A-Za-z]):/(.*)') { return "/mnt/$($Matches[1].ToLower())/$($Matches[2])" }
    throw "Not a Windows path: $WinPath"
}
function Invoke-DddMake([string]$MakeArgs) {
    $Root = Split-Path $PSScriptRoot -Parent
    $Ddd = Join-Path $Root 'ps5-ddd-bypass'
    $Sdk = if ($env:PS5_PAYLOAD_SDK) { $env:PS5_PAYLOAD_SDK } else {
        'd:\Playstation5Backportproject\ps5-payload-sdk-install\ps5-payload-sdk'
    }
    $wslSdk = ConvertTo-WslPath (Resolve-Path -LiteralPath $Sdk).Path
    $wslDdd = ConvertTo-WslPath (Resolve-Path -LiteralPath $Ddd).Path
    $cmd = "cd '$wslDdd' && PS5_PAYLOAD_SDK='$wslSdk' $MakeArgs make clean all"
    wsl bash -lc $cmd
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}