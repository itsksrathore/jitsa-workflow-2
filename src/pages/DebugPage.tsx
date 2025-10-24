// @ts-nocheck
import { useState, useEffect } from 'react';
import { useAuth } from '@/contexts/AuthContext';
import { supabase } from '@/integrations/supabase/client';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { useQueryClient } from '@tanstack/react-query';

export default function DebugPage() {
  const { user, isLoading } = useAuth();
  const queryClient = useQueryClient();
  const [clients, setClients] = useState<any[]>([]);
  const [editors, setEditors] = useState<any[]>([]);
  const [session, setSession] = useState<any>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    loadData();
  }, [user]);

  const loadData = async () => {
    setLoading(true);
    try {
      console.log('🔧 DebugPage: Loading data for user:', user?.id);
      
      // Load session
      const { data: { session: sessionData } } = await supabase.auth.getSession();
      setSession(sessionData);
      
      // Load clients - Load all clients regardless of user authentication
      const { data: clientsData, error: clientsError } = await supabase
        .from('clients')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (clientsError) {
        console.error('❌ DebugPage: Clients error:', clientsError);
      } else {
        console.log('✅ DebugPage: Clients loaded:', clientsData?.length || 0);
        setClients(clientsData || []);
      }
      
      // Load editors - Load all editors regardless of user authentication
      const { data: editorsData, error: editorsError } = await supabase
        .from('editors')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (editorsError) {
        console.error('❌ DebugPage: Editors error:', editorsError);
      } else {
        console.log('✅ DebugPage: Editors loaded:', editorsData?.length || 0);
        setEditors(editorsData || []);
      }
      
    } catch (error) {
      console.error('❌ DebugPage: Error loading data:', error);
    } finally {
      setLoading(false);
    }
  };

  const clearCache = () => {
    console.log('🔧 DebugPage: Clearing React Query cache...');
    queryClient.clear();
    console.log('✅ DebugPage: Cache cleared');
  };

  if (isLoading) {
    return <div className="p-4">Loading...</div>;
  }

  return (
    <div className="p-4 space-y-4">
      <Card>
        <CardHeader>
          <CardTitle>Debug Information</CardTitle>
        </CardHeader>
        <CardContent>
          <div className="space-y-2">
            <p><strong>User ID:</strong> {user?.id || 'Not logged in'}</p>
            <p><strong>User Email:</strong> {user?.email || 'N/A'}</p>
            <p><strong>Session:</strong> {session ? 'Active' : 'No session'}</p>
            <p><strong>Clients Count:</strong> {clients.length}</p>
            <p><strong>Editors Count:</strong> {editors.length}</p>
          </div>
          <div className="flex gap-2 mt-4">
            <Button onClick={loadData} disabled={loading}>
              {loading ? 'Loading...' : 'Reload Data'}
            </Button>
            <Button onClick={clearCache} variant="outline">
              Clear Cache
            </Button>
          </div>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Clients Data</CardTitle>
        </CardHeader>
        <CardContent>
          <pre className="text-xs overflow-auto max-h-40">
            {JSON.stringify(clients, null, 2)}
          </pre>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Editors Data</CardTitle>
        </CardHeader>
        <CardContent>
          <pre className="text-xs overflow-auto max-h-40">
            {JSON.stringify(editors, null, 2)}
          </pre>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Session Data</CardTitle>
        </CardHeader>
        <CardContent>
          <pre className="text-xs overflow-auto max-h-40">
            {JSON.stringify(session, null, 2)}
          </pre>
        </CardContent>
      </Card>
    </div>
  );
}
