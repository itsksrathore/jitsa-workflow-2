import { createRoot } from "react-dom/client";
import App from "./App.tsx";
import "./index.css";
import "./lib/consoleFilter"; // Import console filter to hide GoTrue logs
import "./lib/auth-utils"; // Import auth utilities to clear expired tokens

// Clear any old cached API client data (legacy localhost references)
const APP_VERSION = '2.1.0'; // Updated version for session isolation
const storedVersion = localStorage.getItem('app_version');
if (storedVersion !== APP_VERSION) {
  // Clear old cache on version update
  const keysToKeep = ['current_session_id'];
  const allKeys = Object.keys(localStorage);
  allKeys.forEach(key => {
    if (!keysToKeep.includes(key) && !key.startsWith('session_') && !key.includes('localhost')) {
      localStorage.removeItem(key);
    }
  });
  localStorage.setItem('app_version', APP_VERSION);
  console.log('✅ Cleared old cached data, using session-isolated Supabase');
}

createRoot(document.getElementById("root")!).render(<App />);
