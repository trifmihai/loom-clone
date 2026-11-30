CREATE INDEX IF NOT EXISTS idx_share_links_video_id
  ON share_links(video_id);

-- Revoke the video-scoped grant while its video_id still identifies its scope.
-- The existing foreign-key action will clear that field after this trigger.
CREATE TRIGGER IF NOT EXISTS revoke_share_links_before_video_delete
BEFORE DELETE ON videos
FOR EACH ROW
BEGIN
  UPDATE share_links
  SET revoked_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
  WHERE video_id = OLD.id AND revoked_at IS NULL;
END;
