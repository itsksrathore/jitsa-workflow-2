import { forwardRef, useEffect, useImperativeHandle, useRef, useState } from "react";
import { Card } from "@/components/ui/card";
import { Play, Pause, Volume2, VolumeX, Maximize } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Slider } from "@/components/ui/slider";

interface UniversalVideoPlayerProps {
  url: string;
  onTimeUpdate?: (time: number) => void;
}

export const UniversalVideoPlayer = forwardRef<any, UniversalVideoPlayerProps>(
  ({ url, onTimeUpdate }, ref) => {
    const iframeRef = useRef<HTMLIFrameElement>(null);
    const videoRef = useRef<HTMLVideoElement>(null);
    const [platform, setPlatform] = useState<string>("unknown");
    const [isPlaying, setIsPlaying] = useState(false);
    const [isMuted, setIsMuted] = useState(false);
    const [currentTime, setCurrentTime] = useState(0);
    
    // Update parent component whenever currentTime changes
    useEffect(() => {
      onTimeUpdate?.(currentTime);
    }, [currentTime, onTimeUpdate]);
    const [duration, setDuration] = useState(0);
    const [volume, setVolume] = useState(1);

    useImperativeHandle(ref, () => ({
      seekTo: (seconds: number) => {
        if (platform === 'direct' || platform === 'dropbox') {
          if (videoRef.current) {
            videoRef.current.currentTime = seconds;
          }
        } else if (platform === 'youtube' && iframeRef.current?.contentWindow) {
          try {
            iframeRef.current.contentWindow.postMessage(
              JSON.stringify({ event: 'command', func: 'seekTo', args: [seconds, true] }),
              '*'
            );
          } catch (error) {
            console.log('🔧 YouTube seek failed, using fallback');
            // Fallback: reload iframe with start time
            const videoId = extractYouTubeId(url);
            const origin = window.location.origin;
            const newUrl = `https://www.youtube.com/embed/${videoId}?enablejsapi=1&origin=${encodeURIComponent(origin)}&rel=0&modestbranding=1&showinfo=0&fs=1&controls=1&autoplay=0&loop=0&start=${Math.floor(seconds)}&disablekb=1&iv_load_policy=3`;
            if (iframeRef.current) {
              iframeRef.current.src = newUrl;
            }
          }
        } else if (platform === 'vimeo' && iframeRef.current?.contentWindow) {
          iframeRef.current.contentWindow.postMessage(
            { method: 'setCurrentTime', value: seconds } as any,
            '*'
          );
        }
      },
      getCurrentTime: () => {
        if (platform === 'direct' || platform === 'dropbox') {
          return videoRef.current?.currentTime || 0;
        }
        return currentTime;
      }
    }));

    useEffect(() => {
      detectPlatform(url);
    }, [url]);

    // Fallback time tracking for YouTube using iframe events
    useEffect(() => {
      if (platform === 'youtube' && iframeRef.current) {
        const iframe = iframeRef.current;
        
        // Listen for iframe load events
        const handleLoad = () => {
          console.log('🔧 YouTube iframe loaded, setting up time tracking');
          // Wait a bit for the player to initialize
          setTimeout(() => {
            const cw = iframe.contentWindow;
            if (cw) {
              // Send initial setup commands
              cw.postMessage(JSON.stringify({ 
                event: 'listening', 
                id: Math.floor(Math.random() * 1000000) 
              }), '*');
            }
          }, 2000);
        };

        iframe.addEventListener('load', handleLoad);
        
        return () => {
          iframe.removeEventListener('load', handleLoad);
        };
      }
    }, [platform, url]);

    useEffect(() => {
      const onMessage = (event: MessageEvent) => {
        try {
          // Only handle messages from trusted origins
          if (!event.origin.includes('youtube.com') && 
              !event.origin.includes('vimeo.com') && 
              !event.origin.includes('google.com') &&
              !event.origin.includes('localhost') &&
              !event.origin.includes('127.0.0.1')) {
            return;
          }

          // Handle different message formats
          let data;
          if (typeof event.data === 'string') {
            try {
              data = JSON.parse(event.data);
            } catch (parseError) {
              // Skip non-JSON messages
              return;
            }
          } else {
            data = event.data;
          }
          
          console.log('🔧 YouTube message received:', data);
          
          // YouTube infoDelivery events - most reliable for time tracking
          if (data?.event === 'infoDelivery' && typeof data?.info?.currentTime === 'number') {
            const t = data.info.currentTime as number;
            console.log('🔧 YouTube time update from infoDelivery:', t);
            setCurrentTime(t);
            onTimeUpdate?.(t);
          }
          
          // Vimeo timeupdate events
          if (data?.event === 'timeupdate' && typeof data?.data?.seconds === 'number') {
            const t = data.data.seconds as number;
            setCurrentTime(t);
            onTimeUpdate?.(t);
          }
          
          // YouTube state change events
          if (data?.event === 'onStateChange' && data?.info?.currentTime !== undefined) {
            const t = data.info.currentTime as number;
            console.log('🔧 YouTube time update from onStateChange:', t);
            setCurrentTime(t);
            onTimeUpdate?.(t);
          }
          
          // YouTube player ready event
          if (data?.event === 'onReady') {
            console.log('🔧 YouTube player ready - setting up time tracking');
            // Set up proper event listeners
            const cw = iframeRef.current?.contentWindow;
            if (cw) {
              // Enable info delivery for time tracking
              cw.postMessage(JSON.stringify({ 
                event: 'command', 
                func: 'addEventListener', 
                args: ['onStateChange'] 
              }), '*');
              
              // Request periodic info delivery
              cw.postMessage(JSON.stringify({ 
                event: 'command', 
                func: 'addEventListener', 
                args: ['onPlaybackQualityChange'] 
              }), '*');
            }
          }
          
          // YouTube getCurrentTime response
          if (data?.event === 'command' && data?.func === 'getCurrentTime' && typeof data?.value === 'number') {
            const t = data.value as number;
            console.log('🔧 YouTube time update from getCurrentTime:', t);
            setCurrentTime(t);
            onTimeUpdate?.(t);
          }
        } catch (error) {
          // Silent error handling - don't log YouTube API errors
        }
      };

      if (platform === 'youtube' || platform === 'vimeo' || platform === 'google-drive') {
        window.addEventListener('message', onMessage);
        
        // More frequent polling for YouTube time tracking
        const interval = setInterval(() => {
          const cw = iframeRef.current?.contentWindow;
          if (platform === 'youtube' && cw) {
            try {
              // Request current time
              cw.postMessage(JSON.stringify({ event: 'command', func: 'getCurrentTime' }), '*');
              
              // Request info delivery for better time tracking
              cw.postMessage(JSON.stringify({ event: 'command', func: 'getPlayerState' }), '*');
            } catch (error) {
              // Silent error handling
            }
          }
        }, 1000); // More frequent for better time tracking
        
        return () => {
          window.removeEventListener('message', onMessage);
          clearInterval(interval);
        };
      }
    }, [platform]);

    const detectPlatform = (videoUrl: string) => {
      if (!videoUrl) {
        setPlatform("unknown");
        return;
      }

      if (videoUrl.includes("youtube.com") || videoUrl.includes("youtu.be")) {
        setPlatform("youtube");
      } else if (videoUrl.includes("drive.google.com") || videoUrl.includes("docs.google.com")) {
        setPlatform("google-drive");
      } else if (videoUrl.includes("vimeo.com")) {
        setPlatform("vimeo");
      } else if (videoUrl.includes("dropbox.com")) {
        setPlatform("dropbox");
      } else if (
        videoUrl.includes("onedrive.live.com") || 
        videoUrl.includes("sharepoint.com") || 
        videoUrl.includes("1drv.ms") ||
        videoUrl.includes("-my.sharepoint.com")
      ) {
        setPlatform("onedrive");
      } else if (videoUrl.endsWith('.mp4') || videoUrl.endsWith('.webm') || videoUrl.endsWith('.mov')) {
        setPlatform("direct");
      } else {
        setPlatform("unknown");
      }
    };

    const getEmbedUrl = (videoUrl: string) => {
      if (!videoUrl) return "";

    if (platform === 'youtube') {
        const videoId = extractYouTubeId(videoUrl);
        const origin = window.location.origin;
        return `https://www.youtube.com/embed/${videoId}?enablejsapi=1&origin=${encodeURIComponent(origin)}&rel=0&modestbranding=1&showinfo=0&fs=1&controls=1&autoplay=0&loop=0&start=0&disablekb=1&iv_load_policy=3&widget_referrer=${encodeURIComponent(origin)}`;
      } else if (platform === 'google-drive') {
        const fileId = extractGoogleDriveId(videoUrl);
        return `https://drive.google.com/file/d/${fileId}/preview?usp=sharing`;
      } else if (platform === 'vimeo') {
        const videoId = extractVimeoId(videoUrl);
        return `https://player.vimeo.com/video/${videoId}?byline=0&portrait=0&title=0`;
      } else if (platform === 'onedrive') {
        // Handle OneDrive URLs - convert to embed format
        let embedUrl = videoUrl;
        
        // Handle onedrive.live.com URLs
        if (embedUrl.includes('onedrive.live.com')) {
          // Replace view.aspx with embed.aspx
          embedUrl = embedUrl.replace('view.aspx', 'embed.aspx');
          embedUrl = embedUrl.replace('redir?', 'embed?');
          
          // Add embed parameter if not present
          if (!embedUrl.includes('em=')) {
            embedUrl += embedUrl.includes('?') ? '&em=2' : '?em=2';
          }
        }
        
        // Handle SharePoint URLs
        if (embedUrl.includes('sharepoint.com')) {
          // SharePoint embed format
          embedUrl = embedUrl.replace('?web=1', '');
          if (!embedUrl.includes('action=embedview')) {
            embedUrl += embedUrl.includes('?') ? '&action=embedview' : '?action=embedview';
          }
        }
        
        return embedUrl;
      } else if (platform === 'dropbox') {
        return videoUrl.replace('www.dropbox.com', 'dl.dropboxusercontent.com');
      }

      return videoUrl;
    };

    const extractYouTubeId = (url: string) => {
      const match = url.match(/(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})/);
      return match ? match[1] : "";
    };

    const extractGoogleDriveId = (url: string) => {
      // Handle different Google Drive URL formats
      const patterns = [
        /\/d\/([a-zA-Z0-9_-]+)/,  // Standard format
        /id=([a-zA-Z0-9_-]+)/,     // Alternative format
        /\/file\/d\/([a-zA-Z0-9_-]+)/, // File format
      ];
      
      for (const pattern of patterns) {
        const match = url.match(pattern);
        if (match) return match[1];
      }
      
      return "";
    };

    const extractVimeoId = (url: string) => {
      const match = url.match(/vimeo\.com\/(\d+)/);
      return match ? match[1] : "";
    };

    const handlePlayPause = () => {
      if (videoRef.current) {
        if (isPlaying) {
          videoRef.current.pause();
        } else {
          videoRef.current.play();
        }
        setIsPlaying(!isPlaying);
      }
    };

    const handleMuteToggle = () => {
      if (videoRef.current) {
        videoRef.current.muted = !isMuted;
        setIsMuted(!isMuted);
      }
    };

    const handleVolumeChange = (value: number[]) => {
      if (videoRef.current) {
        videoRef.current.volume = value[0];
        setVolume(value[0]);
      }
    };

    const handleTimeUpdate = () => {
      if (videoRef.current) {
        const time = videoRef.current.currentTime;
        setCurrentTime(time);
        onTimeUpdate?.(time);
      }
    };

    const handleLoadedMetadata = () => {
      if (videoRef.current) {
        setDuration(videoRef.current.duration);
      }
    };

    const handleSeek = (value: number[]) => {
      if (videoRef.current) {
        videoRef.current.currentTime = value[0];
        setCurrentTime(value[0]);
      }
    };

    const handleFullscreen = () => {
      if (videoRef.current) {
        videoRef.current.requestFullscreen();
      }
    };

    const formatTime = (seconds: number) => {
      const mins = Math.floor(seconds / 60);
      const secs = Math.floor(seconds % 60);
      return `${mins}:${secs.toString().padStart(2, "0")}`;
    };

    if (!url) {
      return (
        <div className="w-full aspect-video bg-muted flex items-center justify-center">
          <p className="text-muted-foreground">No video URL provided</p>
        </div>
      );
    }

    // For platforms with native embeds (YouTube, Vimeo, etc.)
    if (["youtube", "google-drive", "vimeo", "onedrive"].includes(platform)) {
      return (
        <div className="w-full aspect-video bg-black">
          <iframe
            ref={iframeRef}
            src={getEmbedUrl(url)}
            className="w-full h-full"
            allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
            allowFullScreen
          />
        </div>
      );
    }

    // For direct video files or unsupported platforms
    if (platform === "direct" || platform === 'dropbox') {
      return (
        <div className="w-full bg-black relative group">
          <video
            ref={videoRef}
            src={url}
            className="w-full aspect-video"
            onTimeUpdate={handleTimeUpdate}
            onLoadedMetadata={handleLoadedMetadata}
            onPlay={() => setIsPlaying(true)}
            onPause={() => setIsPlaying(false)}
          />

          {/* Custom Controls */}
          <div className="absolute bottom-0 left-0 right-0 bg-gradient-to-t from-black/80 to-transparent p-4 opacity-0 group-hover:opacity-100 transition-opacity">
            <Slider
              value={[currentTime]}
              max={duration}
              step={0.1}
              onValueChange={handleSeek}
              className="mb-4"
            />

            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  variant="ghost"
                  onClick={handlePlayPause}
                  className="text-white hover:text-white"
                >
                  {isPlaying ? <Pause className="w-4 h-4" /> : <Play className="w-4 h-4" />}
                </Button>

                <Button
                  size="sm"
                  variant="ghost"
                  onClick={handleMuteToggle}
                  className="text-white hover:text-white"
                >
                  {isMuted ? <VolumeX className="w-4 h-4" /> : <Volume2 className="w-4 h-4" />}
                </Button>

                <Slider
                  value={[volume]}
                  max={1}
                  step={0.1}
                  onValueChange={handleVolumeChange}
                  className="w-24"
                />

                <span className="text-white text-sm ml-2">
                  {formatTime(currentTime)} / {formatTime(duration)}
                </span>
              </div>

              <Button
                size="sm"
                variant="ghost"
                onClick={handleFullscreen}
                className="text-white hover:text-white"
              >
                <Maximize className="w-4 h-4" />
              </Button>
            </div>
          </div>
        </div>
      );
    }

    // Fallback for unknown platforms
    return (
      <div className="w-full aspect-video bg-muted flex flex-col items-center justify-center gap-4 p-6">
        <p className="text-muted-foreground text-center">
          This video platform is not directly supported for embedded playback.
        </p>
        <Button asChild>
          <a href={url} target="_blank" rel="noopener noreferrer">
            Open in New Tab
          </a>
        </Button>
      </div>
    );
  }
);

UniversalVideoPlayer.displayName = "UniversalVideoPlayer";
