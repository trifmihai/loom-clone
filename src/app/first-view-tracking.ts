import * as React from "react";

import { portalApi } from "./portal-api";

type FirstViewTrackingOptions = {
  enabled: boolean;
  passcode?: string;
  token: string;
  videoId?: string;
};

export function useFirstViewTracking({
  enabled,
  passcode,
  token,
  videoId,
}: FirstViewTrackingOptions): () => void {
  const recordedKeyRef = React.useRef("");
  const trackingKey = enabled && videoId ? `${token}:${videoId}` : "";

  React.useEffect(() => {
    if (recordedKeyRef.current !== trackingKey) {
      recordedKeyRef.current = "";
    }
  }, [trackingKey]);

  return React.useCallback(() => {
    if (!trackingKey || !videoId || recordedKeyRef.current === trackingKey) {
      return;
    }

    recordedKeyRef.current = trackingKey;
    void portalApi
      .recordFirstVideoView(token, { videoId }, passcode)
      .catch(() => {
        // Tracking is intentionally non-blocking; playback must remain unaffected.
      });
  }, [passcode, token, trackingKey, videoId]);
}
