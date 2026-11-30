# Pixel Point Publisher

Use PowerShell 7 to upload a local MP4 to Gumlet. The accompanying Codex skill handles the Pixel Point record and verifies the watch link in the signed-in admin workflow.

## Set up once on Windows

1. Use a Gumlet API key scoped to the target video workspace. Find the workspace ID in Gumlet.
2. From this folder, run the command below with your workspace ID. Paste the key into the masked prompt. Windows DPAPI encrypts it for your Windows account in `%LOCALAPPDATA%/PixelPoint/Publisher/gumlet.json`, outside the repository. Keep the key in the prompt or a credential store.

```powershell
./scripts/Publish-PixelPointVideo.ps1 -ConfigureCredential -WorkspaceId '<workspace-id>'
./scripts/Publish-PixelPointVideo.ps1 -CredentialStatus
```

Copy this folder to your personal Codex skills directory as `publish-pixel-point` to enable `$publish-pixel-point`. For a fixed deployment, place `local-settings.json` beside the installed `SKILL.md` with `pixelPointAdminUrl` and `gumletWorkspaceId`. The file contains deployment settings only. The Gumlet dashboard is also available for uploads through an existing signed-in session.

## Upload from PowerShell

The first command is an offline dry run. After confirming the file and destination, supply its hash to the same command.

```powershell
./scripts/Publish-PixelPointVideo.ps1 -VideoPath 'C:/Videos/export.mp4' -PixelPointTarget 'Project / Video'
./scripts/Publish-PixelPointVideo.ps1 -VideoPath 'C:/Videos/export.mp4' -PixelPointTarget 'Project / Video' -ApprovedSha256 '<hash>'
```

If processing outlasts the first run, resume by asset ID.

```powershell
./scripts/Publish-PixelPointVideo.ps1 -AssetId '<asset-id>' -PixelPointTarget 'Project / Video'
```

The uploader also accepts a process-scoped `GUMLET_API_KEY` or a PowerShell `SecureString` through `-ApiKey`. Set `-WorkspaceId` when using either without a saved profile. In Pixel Point, use **Add Gumlet video** or edit the existing video, then verify its watch link.

The script runs locally with PowerShell 7 and uses the account's existing Gumlet quota. Check storage, processing, and streaming allowances if cost is a constraint. [Gumlet usage analytics](https://docs.gumlet.com/video/usage-monitoring/video-usage-analytics)
