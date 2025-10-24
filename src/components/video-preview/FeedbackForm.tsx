import { useState } from "react";
import { useNavigate } from "react-router-dom";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Textarea } from "@/components/ui/textarea";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { MessageSquare, Clock, Send, Timer, LogIn } from "lucide-react";
import { toast } from "sonner";
import { useVideoTimestamp } from "@/hooks/useVideoTimestamp";

interface FeedbackFormProps {
  currentTime: number;
  onAddFeedback: (comment: string, timestamp?: number) => void;
  playerRef?: React.RefObject<any>;
  videoUrl?: string;
  disabled?: boolean;
  disabledMessage?: string;
}

export const FeedbackForm = ({
  currentTime,
  onAddFeedback,
  playerRef,
  videoUrl = "",
  disabled = false,
  disabledMessage = "You don't have permission to add feedback"
}: FeedbackFormProps) => {
  const navigate = useNavigate();
  const [newComment, setNewComment] = useState("");
  
  // Auto-track should be enabled by default only for YouTube
  const isYouTube = videoUrl.includes("youtube.com") || videoUrl.includes("youtu.be");
  const [useCurrentTime, setUseCurrentTime] = useState(isYouTube);
  
  const {
    timestampText,
    setTimestampText,
    isTyping,
    setIsTyping,
    capturedTimestamp,
    formatTime,
    getRealCurrentTime,
    handleTypingStart,
    handleTypingEnd,
    getTimestampForSubmit,
    typingTimeoutRef
  } = useVideoTimestamp({
    currentTime,
    playerRef,
    videoUrl,
    autoTrackEnabled: useCurrentTime
  });


  const handleInsertTimestamp = () => {
    let timestamp;
    if (useCurrentTime) {
      const timeToUse = isTyping ? capturedTimestamp : getRealCurrentTime();
      timestamp = formatTime(timeToUse);
    } else {
      timestamp = timestampText;
    }
    
    setNewComment((prev) => {
      if (prev.trim()) {
        return `${prev} [${timestamp}] `;
      }
      return `[${timestamp}] `;
    });
  };

  const handleSubmit = () => {
    if (!newComment.trim()) return;

    const selectedTs = getTimestampForSubmit(useCurrentTime);
    onAddFeedback(newComment, selectedTs);
    setNewComment("");
    setIsTyping(false);
  };

  return (
    <Card className="shadow-elegant h-full flex flex-col">
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          <MessageSquare className="w-5 h-5" />
          Add Feedback
        </CardTitle>
      </CardHeader>
      <CardContent className="space-y-4 flex-1 flex flex-col">
        {/* Add Comment */}
        <div className="space-y-2 flex-1 flex flex-col">
          <div className="flex items-center justify-between mb-2">
            <label className="text-sm font-medium">Your Feedback</label>
          </div>
          
          <div className="flex-1 relative">
            <Textarea
              placeholder={
                disabled
                  ? disabledMessage
                  : useCurrentTime && isYouTube
                  ? `[${formatTime(getRealCurrentTime())}] Type your feedback here...`
                  : "Type your feedback here..."
              }
              value={newComment}
              disabled={disabled}
              onChange={(e) => {
                const newValue = e.target.value;
                
                // Handle typing detection for auto-track
                if (useCurrentTime && isYouTube) {
                  if (!isTyping && newValue.trim() !== '') {
                    // User started typing - capture current timestamp and insert it
                    const timestamp = handleTypingStart();
                    
                    // Auto-insert timestamp at the beginning if not already present
                    if (timestamp && !newValue.startsWith('[')) {
                      setNewComment(`[${formatTime(timestamp)}] ${newValue}`);
                      return; // Don't set the comment without timestamp
                    }
                  }
                  
                  // Handle typing end
                  handleTypingEnd();
                }
                
                setNewComment(newValue);
              }}
              className="flex-1 resize-none"
            />
          </div>
          
          {/* Timestamp Controls */}
          <div className="space-y-2">
            <div className="flex items-center gap-2">
              <input
                type="checkbox"
                checked={useCurrentTime}
                onChange={(e) => {
                  const shouldEnable = e.target.checked;
                  
                  // Only allow enabling auto-track for YouTube
                  if (shouldEnable && !isYouTube) {
                    toast.info("Auto-tracking is currently only available for YouTube videos. Our team is working on enabling it for all platforms in the future.", {
                      duration: 5000
                    });
                    return;
                  }
                  
                  setUseCurrentTime(shouldEnable);
                  if (shouldEnable) setTimestampText(formatTime(currentTime));
                }}
                className="rounded border-gray-300"
              />
              <label className="text-sm">Auto-track video time</label>
            </div>
            
            {useCurrentTime && isYouTube && (
              <p className="text-xs text-muted-foreground text-green-600">
                ✓ Auto-tracking enabled for YouTube
              </p>
            )}
            
            {!useCurrentTime && (
              <div className="space-y-2">
                <div className="flex items-center gap-2">
                  <Input
                    value={timestampText}
                    onChange={(e) => setTimestampText(e.target.value)}
                    placeholder="mm:ss or h:mm:ss"
                    className="h-8 flex-1"
                  />
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={handleInsertTimestamp}
                    className="h-8 px-3 text-xs"
                  >
                    <Timer className="w-3 h-3 mr-1" />
                    Add Timestamp
                  </Button>
                </div>
                <p className="text-xs text-muted-foreground">
                  Enter time manually (e.g., 1:23 or 1:23:45) and click Add Timestamp
                </p>
              </div>
            )}
          </div>

          <Button
            onClick={handleSubmit}
            className="w-full"
            disabled={disabled || !newComment.trim()}
            size="lg"
            title={disabled ? disabledMessage : undefined}
          >
            <Send className="w-4 h-4 mr-2" />
            {disabled ? "View Only Access" : "Submit Feedback"}
          </Button>
          
          {disabled && disabledMessage?.includes("login") && (
            <div className="space-y-2">
              <p className="text-xs text-center text-muted-foreground text-amber-600">
                {disabledMessage}
              </p>
              <Button
                onClick={() => {
                  toast.info("Redirecting to login...", { duration: 2000 });
                  navigate("/auth");
                }}
                variant="outline"
                className="w-full"
                size="sm"
              >
                <LogIn className="w-4 h-4 mr-2" />
                Login to Add Feedback
              </Button>
            </div>
          )}
          
          {disabled && !disabledMessage?.includes("login") && (
            <p className="text-xs text-center text-muted-foreground text-amber-600 mt-2">
              {disabledMessage}
            </p>
          )}
        </div>
      </CardContent>
    </Card>
  );
};
