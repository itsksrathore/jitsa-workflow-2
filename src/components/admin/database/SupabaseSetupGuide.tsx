import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { CheckCircle2, ExternalLink } from "lucide-react";
import { Button } from "@/components/ui/button";

export function SupabaseSetupGuide() {
  return (
    <Card className="border-blue-200 bg-blue-50/50 dark:border-blue-900 dark:bg-blue-950/20">
      <CardHeader>
        <CardTitle className="text-blue-900 dark:text-blue-100 flex items-center gap-2">
          📘 Supabase Connection Guide
        </CardTitle>
        <CardDescription className="text-blue-800 dark:text-blue-200">
          Follow these steps to connect your app to Supabase
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-6">
        {/* Step 1 */}
        <div className="space-y-2">
          <div className="flex items-start gap-3">
            <div className="flex-shrink-0 w-8 h-8 rounded-full bg-blue-600 text-white flex items-center justify-center font-bold">
              1
            </div>
            <div className="flex-1">
              <h3 className="font-semibold text-blue-900 dark:text-blue-100 mb-2">
                Create or Access Your Supabase Project
              </h3>
              <p className="text-sm text-blue-800 dark:text-blue-200 mb-3">
                Go to <a href="https://supabase.com" target="_blank" rel="noopener noreferrer" className="underline inline-flex items-center gap-1">
                  supabase.com <ExternalLink className="h-3 w-3" />
                </a> and sign in. Create a new project or select an existing one.
              </p>
            </div>
          </div>
        </div>

        {/* Step 2 */}
        <div className="space-y-2">
          <div className="flex items-start gap-3">
            <div className="flex-shrink-0 w-8 h-8 rounded-full bg-blue-600 text-white flex items-center justify-center font-bold">
              2
            </div>
            <div className="flex-1">
              <h3 className="font-semibold text-blue-900 dark:text-blue-100 mb-2">
                Run the Migration SQL File
              </h3>
              <p className="text-sm text-blue-800 dark:text-blue-200 mb-3">
                This is <strong>CRITICAL</strong>! You must run the <code className="bg-blue-200 dark:bg-blue-900 px-2 py-1 rounded">migration.sql</code> file to create all tables.
              </p>
              <ol className="list-disc list-inside space-y-1 text-sm text-blue-800 dark:text-blue-200 ml-4">
                <li>In your Supabase project, go to "SQL Editor"</li>
                <li>Click "New Query"</li>
                <li>Copy and paste the entire contents of <code className="bg-blue-200 dark:bg-blue-900 px-1 rounded">migration.sql</code></li>
                <li>Click "Run" to execute the migration</li>
                <li>Wait for it to complete (should show "Success")</li>
              </ol>
            </div>
          </div>
        </div>

        {/* Step 3 */}
        <div className="space-y-2">
          <div className="flex items-start gap-3">
            <div className="flex-shrink-0 w-8 h-8 rounded-full bg-blue-600 text-white flex items-center justify-center font-bold">
              3
            </div>
            <div className="flex-1">
              <h3 className="font-semibold text-blue-900 dark:text-blue-100 mb-2">
                Get Your API Credentials
              </h3>
              <p className="text-sm text-blue-800 dark:text-blue-200 mb-3">
                In your Supabase project:
              </p>
              <ol className="list-disc list-inside space-y-1 text-sm text-blue-800 dark:text-blue-200 ml-4">
                <li>Click on "Settings" (gear icon) in the left sidebar</li>
                <li>Navigate to "API" section</li>
                <li>Copy the <strong>"Project URL"</strong> (starts with https://)</li>
                <li>Copy the <strong>"anon public"</strong> key (NOT the service_role key)</li>
              </ol>
            </div>
          </div>
        </div>

        {/* Step 4 */}
        <div className="space-y-2">
          <div className="flex items-start gap-3">
            <div className="flex-shrink-0 w-8 h-8 rounded-full bg-blue-600 text-white flex items-center justify-center font-bold">
              4
            </div>
            <div className="flex-1">
              <h3 className="font-semibold text-blue-900 dark:text-blue-100 mb-2">
                Configure Connection in Admin Panel
              </h3>
              <p className="text-sm text-blue-800 dark:text-blue-200 mb-3">
                In the "Database Providers" tab above:
              </p>
              <ol className="list-disc list-inside space-y-1 text-sm text-blue-800 dark:text-blue-200 ml-4">
                <li>Click "Switch to Supabase" button</li>
                <li>Enter your Project URL and anon key</li>
                <li>Click "Test & Continue" to verify the connection</li>
                <li>If successful, confirm the switch</li>
                <li>The page will refresh automatically</li>
              </ol>
            </div>
          </div>
        </div>

        {/* Success checklist */}
        <Alert className="border-green-200 bg-green-50 dark:bg-green-950/20 dark:border-green-800">
          <CheckCircle2 className="h-4 w-4 text-green-600" />
          <AlertDescription className="text-green-800 dark:text-green-200">
            <p className="font-semibold mb-2">✅ Once connected successfully:</p>
            <ul className="list-disc list-inside space-y-1 text-sm ml-2">
              <li>All your app data will be stored in Supabase</li>
              <li>You'll have real-time sync capabilities</li>
              <li>Your data will be backed up automatically</li>
              <li>You can scale to millions of users</li>
            </ul>
          </AlertDescription>
        </Alert>

        {/* Common issues */}
        <div className="p-4 bg-yellow-50 dark:bg-yellow-950/20 border border-yellow-200 dark:border-yellow-900 rounded-lg">
          <h4 className="font-semibold text-yellow-900 dark:text-yellow-100 mb-2">
            ⚠️ Common Issues:
          </h4>
          <ul className="list-disc list-inside space-y-1 text-sm text-yellow-800 dark:text-yellow-200 ml-2">
            <li><strong>Connection failed:</strong> Make sure migration.sql was executed successfully</li>
            <li><strong>Wrong credentials:</strong> Use "anon public" key, not "service_role"</li>
            <li><strong>URL format:</strong> Must be https://xxxxx.supabase.co (no trailing slash)</li>
            <li><strong>Tables not found:</strong> Run migration.sql in SQL Editor first</li>
          </ul>
        </div>
      </CardContent>
    </Card>
  );
}
