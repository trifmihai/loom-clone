---
name: publish-pixel-point
description: Use when the user wants to upload a local video to Gumlet and publish it in Pixel Point as a new video or a replacement that keeps its existing watch link.
---

# Publish to Pixel Point

## Collect the missing details

On a bare `$publish-pixel-point` invocation, ask for these three items together.

1. **Video file** — The full local path or an attachment.
2. **Video title** — The filename is fine. A replacement can keep the current title.
3. **Pixel Point destination** — A project name for a new video, or the watch link for an in-place replacement.

Use details already supplied. Ask only for unresolved essentials. Default to a new video for a named project and use a meaningful filename as its title when none is specified. For an existing watch link supplied for an update, preserve the current title unless the user supplies a new one. Resolve the exact file and destination before uploading.

The completed intake authorizes the requested upload and publish. If the user requests a preview, give them the playable local video and wait for their go-ahead.

## Publish

1. Use `local-settings.json` alongside this file if present for the Pixel Point admin URL and Gumlet workspace. Otherwise use the deployment and workspace identified in the request, repository, or uploader profile. Open the signed-in Pixel Point admin and match the exact project or existing video. Check for an existing matching publish before creating a new one.
2. For a finished MP4, run `scripts/Publish-PixelPointVideo.ps1 -CredentialStatus` from this skill directory to check for a local or environment credential. When available, run the uploader as described in [the local publisher guide](README.md). Run its dry run and supply the resulting SHA-256 yourself for the already-authorized upload. Use the signed-in Gumlet Video Library device upload when the script cannot authenticate or the file is in another supported format. Use the designated workspace. If the user requires zero added charges, verify there is room for the upload under the existing allowance and that the selected processing settings fit it. Leave plan changes and paid add-ons outside the workflow.
3. Wait for the Gumlet asset to be ready. Capture the asset ID and obtain duration, thumbnail, and resolution from available metadata. If processing is still underway or the response was interrupted, check the existing asset by ID before any retry. Use Gumlet MCP's `get_asset_details` when connected, or run the uploader with `-AssetId`. Reuse the ready asset if only Pixel Point failed.
4. In Pixel Point, use **Add Gumlet video** for a new video or **Edit video** on the existing record for a replacement. Save the Gumlet asset ID, intended title, and available duration and thumbnail. Preserve the original link and access settings for a replacement. For a new video, create or retrieve its single-video watch link through the normal share settings. If saving times out, look for the asset ID in the destination before retrying.
5. Open the watch link, confirm it shows the intended video, and verify that playback starts. For a replacement, verify the original link. Return the watch link first with title, duration, and resolution when available. If blocked after uploading, report the asset ID so the next run can resume.

If sign-in or credential setup is required, ask for that specific action at the point of need. Use the secure PowerShell prompt or the provider's sign-in flow for credentials.
