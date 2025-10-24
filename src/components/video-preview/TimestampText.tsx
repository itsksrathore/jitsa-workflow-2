import { Clock } from "lucide-react";
import { extractTimestamps } from "@/lib/video-utils";

interface TimestampTextProps {
  text: string;
  onSeekToTimestamp: (seconds: number) => void;
}

/**
 * Render comment text with clickable timestamps
 * Parses timestamps like [1:23], [0:45], [1:23:45] and makes them clickable
 */
export const TimestampText = ({ text, onSeekToTimestamp }: TimestampTextProps) => {
  const parts = extractTimestamps(text);

  return (
    <>
      {parts.map((part, index) => {
        if (part.isTimestamp && part.timestamp !== undefined) {
          return (
            <button
              key={`timestamp-${index}`}
              onClick={() => onSeekToTimestamp(part.timestamp!)}
              className="inline-flex items-center px-1.5 py-0.5 rounded text-xs font-medium bg-primary/10 text-primary hover:bg-primary/20 cursor-pointer transition-colors"
            >
              <Clock className="w-3 h-3 mr-1" />
              {part.text}
            </button>
          );
        }
        return <span key={`text-${index}`}>{part.text}</span>;
      })}
    </>
  );
};
