import { useState, useEffect, useRef } from "react";

interface UseVideoTimestampProps {
  currentTime: number;
  playerRef?: React.RefObject<any>;
  videoUrl?: string;
  autoTrackEnabled?: boolean;
}

export const useVideoTimestamp = ({
  currentTime,
  playerRef,
  videoUrl = "",
  autoTrackEnabled = false
}: UseVideoTimestampProps) => {
  const [timestampText, setTimestampText] = useState("0:00");
  const [isTyping, setIsTyping] = useState(false);
  const [capturedTimestamp, setCapturedTimestamp] = useState(0);
  const typingTimeoutRef = useRef<NodeJS.Timeout | null>(null);
  
  // Check if video is YouTube
  const isYouTube = videoUrl.includes("youtube.com") || videoUrl.includes("youtu.be");

  const formatTime = (seconds: number) => {
    const hours = Math.floor(seconds / 3600);
    const mins = Math.floor((seconds % 3600) / 60);
    const secs = Math.floor(seconds % 60);
    
    if (hours > 0) {
      return `${hours}:${mins.toString().padStart(2, "0")}:${secs.toString().padStart(2, "0")}`;
    }
    return `${mins}:${secs.toString().padStart(2, "0")}`;
  };

  const getRealCurrentTime = () => {
    // Try to get time from video player first
    if (playerRef?.current?.getCurrentTime) {
      const playerTime = playerRef.current.getCurrentTime();
      if (playerTime > 0) {
        return playerTime;
      }
    }
    
    // Fallback to direct video element access
    const videoElement = document.querySelector('video');
    if (videoElement && videoElement.currentTime > 0) {
      return videoElement.currentTime;
    }
    
    // For YouTube videos, try to extract time from iframe
    const youtubeIframe = document.querySelector('iframe[src*="youtube.com"]') as HTMLIFrameElement;
    if (youtubeIframe && youtubeIframe.contentWindow) {
      try {
        youtubeIframe.contentWindow.postMessage(JSON.stringify({ 
          event: 'command', 
          func: 'getCurrentTime' 
        }), '*');
      } catch (e) {
        // Silent error handling
      }
    }
    
    // For Google Drive videos, try to extract time from iframe
    const googleDriveIframe = document.querySelector('iframe[src*="drive.google.com"]') as HTMLIFrameElement;
    if (googleDriveIframe) {
      // Google Drive doesn't support time tracking via iframe API
      // We'll rely on manual input for Google Drive
      return 0; // Force manual input for Google Drive
    }
    
    // Last fallback to passed currentTime
    return currentTime;
  };

  const parseTime = (text: string) => {
    const parts = text.split(":").map((p) => p.trim());
    
    // Handle h:mm:ss format (hour:minute:second)
    if (parts.length === 3) {
      const h = parseInt(parts[0], 10);
      const m = parseInt(parts[1], 10);
      const s = parseInt(parts[2], 10);
      return (isNaN(h) || isNaN(m) || isNaN(s)) ? 0 : h * 3600 + m * 60 + s;
    }
    
    // Handle mm:ss format (minute:second)
    if (parts.length === 2) {
      const m = parseInt(parts[0], 10);
      const s = parseInt(parts[1], 10);
      return (isNaN(m) || isNaN(s)) ? 0 : m * 60 + s;
    }
    
    // Handle single number (seconds)
    const v = parseInt(text, 10);
    return isNaN(v) ? 0 : v;
  };

  useEffect(() => {
    if (autoTrackEnabled) {
      const realTime = getRealCurrentTime();
      const formattedTime = formatTime(realTime);
      setTimestampText(formattedTime);
    } else if (!timestampText) {
      setTimestampText("0:00");
    }
  }, [currentTime, autoTrackEnabled, timestampText]);

  const handleTypingStart = () => {
    if (autoTrackEnabled && isYouTube) {
      const timestamp = getRealCurrentTime();
      setIsTyping(true);
      setCapturedTimestamp(timestamp);
      return timestamp;
    }
    return null;
  };

  const handleTypingEnd = () => {
    if (typingTimeoutRef.current) {
      clearTimeout(typingTimeoutRef.current);
    }
    
    typingTimeoutRef.current = setTimeout(() => {
      setIsTyping(false);
      setCapturedTimestamp(0);
    }, 2000);
  };

  const getTimestampForSubmit = (useCurrentTime: boolean) => {
    if (useCurrentTime) {
      return isTyping ? capturedTimestamp : getRealCurrentTime();
    }
    return parseTime(timestampText);
  };

  return {
    timestampText,
    setTimestampText,
    isTyping,
    setIsTyping,
    capturedTimestamp,
    setCapturedTimestamp,
    isYouTube,
    formatTime,
    getRealCurrentTime,
    parseTime,
    handleTypingStart,
    handleTypingEnd,
    getTimestampForSubmit,
    typingTimeoutRef
  };
};
