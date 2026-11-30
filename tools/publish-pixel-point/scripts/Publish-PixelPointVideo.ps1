#Requires -Version 7.0
[CmdletBinding(DefaultParameterSetName = 'File')]
param(
    [Parameter(Mandatory, ParameterSetName = 'File')]
    [string]$VideoPath,

    [Parameter(ParameterSetName = 'File')]
    [ValidatePattern('^[0-9a-fA-F]{64}$')]
    [string]$ApprovedSha256,

    [Parameter(Mandatory, ParameterSetName = 'Status')]
    [ValidatePattern('^[0-9a-fA-F]{24}$')]
    [string]$AssetId,

    [Parameter(Mandatory, ParameterSetName = 'File')]
    [Parameter(Mandatory, ParameterSetName = 'Status')]
    [ValidateNotNullOrEmpty()]
    [string]$PixelPointTarget,

    [Parameter(ParameterSetName = 'File')]
    [Parameter(ParameterSetName = 'Status')]
    [Parameter(Mandatory, ParameterSetName = 'Configure')]
    [ValidatePattern('^[0-9a-fA-F]{24}$')]
    [string]$WorkspaceId,

    [Parameter(ParameterSetName = 'File')]
    [Parameter(ParameterSetName = 'Status')]
    [securestring]$ApiKey,

    [Parameter(Mandatory, ParameterSetName = 'Configure')]
    [switch]$ConfigureCredential,

    [Parameter(Mandatory, ParameterSetName = 'CredentialStatus')]
    [switch]$CredentialStatus
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$gumletAssetsUrl = 'https://api.gumlet.com/v1/video/assets'
$profilePath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'PixelPoint/Publisher/gumlet.json'

function Read-PublisherProfile([string]$Path) {
    if (-not $IsWindows -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return
    }
    try {
        $saved = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
        if ($saved.workspaceId -notmatch '^[0-9a-fA-F]{24}$' -or -not $saved.encryptedApiKey) {
            throw 'Invalid profile'
        }
        $saved
    } catch {
        throw 'The local Gumlet profile could not be read. Run -ConfigureCredential again under your Windows account.'
    }
}

function Save-PublisherProfile([string]$Path, [string]$Id, [securestring]$Key) {
    if (-not $IsWindows) {
        throw 'Persistent credentials require Windows DPAPI. A process-scoped key can still be used.'
    }
    if (-not $Key -or $Key.Length -eq 0) {
        throw 'Enter a Gumlet API key.'
    }
    $directory = Split-Path -Parent $Path
    $null = [IO.Directory]::CreateDirectory($directory)
    $temporary = Join-Path $directory ([guid]::NewGuid().ToString('N') + '.tmp')
    try {
        @{
            workspaceId = $Id
            encryptedApiKey = ConvertFrom-SecureString -SecureString $Key
        } | ConvertTo-Json -Compress | Set-Content -LiteralPath $temporary
        [IO.File]::Move($temporary, $Path, $true)
    } finally {
        if (Test-Path -LiteralPath $temporary -PathType Leaf) {
            Remove-Item -LiteralPath $temporary
        }
    }
}

function Open-PublisherKey($Profile) {
    try {
        $Profile.encryptedApiKey | ConvertTo-SecureString
    } catch {
        throw 'Windows could not unlock the saved Gumlet key. Run -ConfigureCredential under your Windows account.'
    }
}

if ($ConfigureCredential) {
    if (-not $IsWindows) { throw 'Persistent credentials require Windows.' }
    $enteredKey = Read-Host 'Gumlet API key for this workspace' -AsSecureString
    try {
        Save-PublisherProfile -Path $profilePath -Id $WorkspaceId -Key $enteredKey
    } finally {
        if ($enteredKey) { $enteredKey.Dispose() }
    }
    return [pscustomobject]@{ Status = 'configured'; WorkspaceId = $WorkspaceId }
}

$publisherProfile = Read-PublisherProfile $profilePath
if ($CredentialStatus) {
    $savedKey = $null
    try {
        if ($publisherProfile) { $savedKey = Open-PublisherKey $publisherProfile }
        return [pscustomobject]@{
            Status = 'credential-status'
            StoredCredentialAvailable = [bool]($savedKey -and $savedKey.Length -gt 0)
            EnvironmentCredentialAvailable = [bool]$env:GUMLET_API_KEY
            WorkspaceId = $publisherProfile.workspaceId
        }
    } finally {
        if ($savedKey) { $savedKey.Dispose() }
    }
}
if (-not $WorkspaceId -and $publisherProfile) { $WorkspaceId = $publisherProfile.workspaceId }

function Get-GumletApiKey {
    if (-not $WorkspaceId) {
        throw 'Specify -WorkspaceId or run -ConfigureCredential for your Gumlet workspace.'
    }
    if ($ApiKey) { return $ApiKey }
    if ($env:GUMLET_API_KEY) { return ConvertTo-SecureString $env:GUMLET_API_KEY -AsPlainText -Force }
    if ($publisherProfile) {
        if ($publisherProfile.workspaceId -ine $WorkspaceId) {
            throw 'The saved key is paired with a different Gumlet workspace.'
        }
        return Open-PublisherKey $publisherProfile
    }
    throw 'A Gumlet API credential is required. Run -ConfigureCredential in PowerShell or use the signed-in Gumlet dashboard.'
}

function Invoke-GumletApi($Method, $Uri, [securestring]$Credential, $Body) {
    $request = @{
        Uri = $Uri
        Method = $Method
        Authentication = 'Bearer'
        Token = $Credential
        MaximumRedirection = 0
        TimeoutSec = 20
        ErrorAction = 'Stop'
    }
    if ($Body) {
        $request.Body = $Body | ConvertTo-Json -Compress
        $request.ContentType = 'application/json'
    }
    try {
        Invoke-RestMethod @request
    } catch {
        $response = $_.Exception.PSObject.Properties['Response']
        if ($response.Value.StatusCode) {
            throw "Gumlet API returned HTTP $([int]$response.Value.StatusCode) during $Method."
        }
        throw "Gumlet API could not be reached during $Method."
    }
}

if ($PSCmdlet.ParameterSetName -eq 'File') {
    $file = Get-Item -LiteralPath $VideoPath
    if ($file -isnot [IO.FileInfo] -or $file.Extension -ine '.mp4' -or $file.Length -eq 0) {
        throw 'Choose a non-empty MP4 file.'
    }

    # Hold the file open against changes until the verified bytes are sent.
    $videoStream = [IO.File]::Open($file.FullName, 'Open', 'Read', 'Read')
    try {
        $sha256 = (Get-FileHash -InputStream $videoStream -Algorithm SHA256).Hash
        if (-not $ApprovedSha256) {
            return [pscustomobject]@{
                Status = 'preview'
                File = $file.FullName
                FileBytes = $videoStream.Length
                Sha256 = $sha256
                WorkspaceId = $WorkspaceId
                PixelPointTarget = $PixelPointTarget
            }
        }
        if ($sha256 -ine $ApprovedSha256) {
            throw 'The approved SHA-256 does not match the current file.'
        }

        $credential = Get-GumletApiKey
        $created = Invoke-GumletApi 'Post' "$gumletAssetsUrl/upload" $credential @{
            workspace_id = $WorkspaceId
            title = $file.BaseName
            format = 'ABR'
        }
        $AssetId = [string]$created.asset_id
        if ($AssetId -notmatch '^[0-9a-fA-F]{24}$') {
            throw 'Gumlet did not return an asset ID. Check the Video Library before trying another upload.'
        }
        Write-Host "Gumlet asset $AssetId"

        $uploadUri = $null
        if (-not [uri]::TryCreate([string]$created.upload_url, 'Absolute', [ref]$uploadUri) -or
            $uploadUri.Scheme -ne 'https' -or $uploadUri.UserInfo) {
            throw "Gumlet did not return a valid HTTPS upload URL for asset $AssetId."
        }
        try {
            $null = Invoke-WebRequest -Uri $uploadUri -Method Put -InFile $file.FullName `
                -ContentType 'video/mp4' -MaximumRedirection 0 -TimeoutSec 600 -ErrorAction Stop
        } catch {
            throw "The upload for asset $AssetId did not complete. Check its status before starting another upload."
        }
    } finally {
        $videoStream.Dispose()
    }
} else {
    $credential = Get-GumletApiKey
}

for ($attempt = 0; $attempt -lt 48; $attempt++) {
    try {
        $asset = Invoke-GumletApi 'Get' "$gumletAssetsUrl/$AssetId" $credential
    } catch {
        throw "Could not check Gumlet asset $AssetId. Resume with -AssetId. $($_.Exception.Message)"
    }
    if ($asset.asset_id -ine $AssetId -or ($asset.workspace_id -and $asset.workspace_id -ine $WorkspaceId)) {
        throw 'Gumlet returned a different asset or workspace.'
    }
    if ($asset.status -eq 'ready') {
        return [pscustomobject]@{
            Status = 'ready'
            AssetId = $AssetId
            DurationSeconds = $asset.input.duration
            ThumbnailUrl = @($asset.output.thumbnail_url)[0]
            PixelPointTarget = $PixelPointTarget
        }
    }
    if ($asset.status -in @('errored', 'deleted')) {
        throw "Gumlet reported '$($asset.status)' for asset $AssetId."
    }
    Start-Sleep -Seconds 5
}
throw "Gumlet is still processing asset $AssetId. Check again with -AssetId to avoid creating another asset."
