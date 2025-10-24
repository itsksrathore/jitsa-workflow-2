/**
 * Format seconds to time string (mm:ss or h:mm:ss)
 */
export const formatTime = (seconds: number): string => {
  const hours = Math.floor(seconds / 3600);
  const mins = Math.floor((seconds % 3600) / 60);
  const secs = Math.floor(seconds % 60);
  
  if (hours > 0) {
    return `${hours}:${mins.toString().padStart(2, "0")}:${secs.toString().padStart(2, "0")}`;
  }
  return `${mins}:${secs.toString().padStart(2, "0")}`;
};

/**
 * Parse timestamp string to seconds
 * Supports formats: [1:23], [0:45], [1:23:45]
 */
export const parseTimestamp = (timestampMatch: RegExpExecArray): number => {
  const hours = timestampMatch[3] ? parseInt(timestampMatch[1], 10) : 0;
  const minutes = timestampMatch[3] ? parseInt(timestampMatch[2], 10) : parseInt(timestampMatch[1], 10);
  const seconds = timestampMatch[3] ? parseInt(timestampMatch[3], 10) : parseInt(timestampMatch[2], 10);
  return hours * 3600 + minutes * 60 + seconds;
};

/**
 * Extract timestamps from text
 * Returns array of {text, timestamp, isTimestamp}
 */
export const extractTimestamps = (text: string): Array<{
  text: string;
  timestamp?: number;
  isTimestamp: boolean;
}> => {
  const timestampRegex = /\[(\d+):(\d+)(?::(\d+))?\]/g;
  const parts: Array<{ text: string; timestamp?: number; isTimestamp: boolean }> = [];
  let lastIndex = 0;
  let match;

  while ((match = timestampRegex.exec(text)) !== null) {
    // Add text before the timestamp
    if (match.index > lastIndex) {
      parts.push({
        text: text.substring(lastIndex, match.index),
        isTimestamp: false
      });
    }

    // Add timestamp
    parts.push({
      text: match[0].slice(1, -1), // Remove brackets
      timestamp: parseTimestamp(match),
      isTimestamp: true
    });

    lastIndex = match.index + match[0].length;
  }

  // Add remaining text
  if (lastIndex < text.length) {
    parts.push({
      text: text.substring(lastIndex),
      isTimestamp: false
    });
  }

  return parts.length > 0 ? parts : [{ text, isTimestamp: false }];
};
