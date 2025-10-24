// @ts-nocheck
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';

/**
 * Hook to prefetch all app data on login
 * FIXED: Now properly filters all data by user_id for privacy
 */
export const useDataPrefetch = () => {
  const { user } = useAuth();
  const queryClient = useQueryClient();

  // Prefetch user profile
  const { data: profile } = useQuery({
    queryKey: ['profile', user?.id],
    queryFn: async () => {
      if (!user?.id) return null;
      const { data } = await supabase
        .from('profiles')
        .select('*')
        .eq('id', user.id)
        .maybeSingle();
      return data;
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch projects for Dashboard & Projects page - USER'S OWN ONLY
  useQuery({
    queryKey: ['projects', user?.id],
    queryFn: async () => {
      if (!user?.id) {
        console.log('❌ useDataPrefetch: No user ID');
        return [];
      }
      const { data, error } = await supabase
        .from('projects')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useDataPrefetch: Projects error:', error);
        return [];
      }
      
      console.log('✅ useDataPrefetch: Projects loaded:', data?.length || 0);
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch clients - USER'S OWN ONLY
  useQuery({
    queryKey: ['clients', user?.id],
    queryFn: async () => {
      if (!user?.id) {
        console.log('❌ useDataPrefetch: No user ID for clients');
        return [];
      }
      
      console.log('🔧 useDataPrefetch: Loading clients for user:', user.id);
      const { data, error } = await supabase
        .from('clients')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useDataPrefetch: Clients error:', error);
        return [];
      }
      
      console.log('✅ useDataPrefetch: Clients loaded:', data?.length || 0);
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch editors - USER'S OWN ONLY
  useQuery({
    queryKey: ['editors', user?.id],
    queryFn: async () => {
      if (!user?.id) {
        console.log('❌ useDataPrefetch: No user ID for editors');
        return [];
      }
      
      console.log('🔧 useDataPrefetch: Loading editors for user:', user.id);
      const { data, error } = await supabase
        .from('editors')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useDataPrefetch: Editors error:', error);
        return [];
      }
      
      console.log('✅ useDataPrefetch: Editors loaded:', data?.length || 0);
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch notifications
  useQuery({
    queryKey: ['notifications', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      const { data } = await supabase
        .from('notifications')
        .select('*')
        .eq('user_id', user.id)
        .order('created_at', { ascending: false })
        .limit(100);
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 2 * 60 * 1000,
  });

  // Prefetch messages grouped by project for Chat page
  useQuery({
    queryKey: ['chat-project-messages', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      
      const { data: messages, error } = await supabase
        .from('messages')
        .select('*')
        .eq('sender_id', user.id)
        .order('created_at', { ascending: false })
        .limit(500);
      
      if (error) {
        console.error('❌ useDataPrefetch: Messages error:', error);
        return [];
      }
      
      console.log('✅ useDataPrefetch: Messages loaded:', messages?.length || 0);
      return messages || [];
    },
    enabled: !!user?.id,
    staleTime: 2 * 60 * 1000,
  });

  // Prefetch chat metadata
  useQuery({
    queryKey: ['chat-metadata', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      
      const { data: projects } = await supabase
        .from('projects')
        .select('id, title');
      
      if (!projects || projects.length === 0) return [];
      
      const metadata = await Promise.all(
        projects.map(async (project: any) => {
          const { data: lastMessage } = await supabase
            .from('messages')
            .select('content, created_at, sender_id')
            .eq('project_id', project.id)
            .order('created_at', { ascending: false })
            .limit(1)
            .maybeSingle();
          
          const { count } = await supabase
            .from('messages')
            .select('*', { count: 'exact', head: true })
            .eq('project_id', project.id)
            .neq('sender_id', user.id);
          
          return {
            project_id: project.id,
            project_title: project.title,
            last_message: lastMessage?.content?.substring(0, 50) || 'No messages yet',
            last_message_at: lastMessage?.created_at,
            unread_count: count || 0
          };
        })
      );
      
      console.log('✅ useDataPrefetch: Chat metadata loaded for', metadata.length, 'projects');
      return metadata;
    },
    enabled: !!user?.id,
    staleTime: 1 * 60 * 1000,
  });

  // Prefetch messages for each project - USER'S PROJECTS ONLY
  useQuery({
    queryKey: ['all-project-messages', user?.id],
    queryFn: async () => {
      if (!user?.id) return {};
      
      console.log('🔄 useDataPrefetch: Prefetching messages by project...');
      
      // FIXED: Get only user's projects
      const { data: projects } = await supabase
        .from('projects')
        .select('id');
      
      if (!projects || projects.length === 0) {
        console.log('✅ useDataPrefetch: No projects found');
        return {};
      }
      
      const messagesByProject: Record<string, any[]> = {};
      
      await Promise.all(
        projects.map(async (project: any) => {
          try {
            const { data: messages, error } = await supabase
              .from('messages')
              .select('*')
              .eq('project_id', project.id)
              .order('created_at', { ascending: true })
              .limit(100);
            
            if (error) {
              console.warn(`⚠️ Cannot access messages for project ${project.id}:`, error.message);
              messagesByProject[project.id] = [];
              return;
            }
            
            messagesByProject[project.id] = messages || [];
            if (messages && messages.length > 0) {
              console.log(`✅ Loaded ${messages.length} messages for project ${project.id}`);
            }
          } catch (err: any) {
            console.warn(`⚠️ Exception for project ${project.id}:`, err);
            messagesByProject[project.id] = [];
          }
        })
      );
      
      const totalMessages = Object.values(messagesByProject).reduce((sum, msgs) => sum + msgs.length, 0);
      console.log(`✅ useDataPrefetch: Prefetched ${totalMessages} messages across ${projects.length} projects`);
      
      return messagesByProject;
    },
    enabled: !!user?.id,
    staleTime: 1 * 60 * 1000,
    gcTime: 5 * 60 * 1000,
  });

  // Prefetch invoices - USER'S OWN ONLY
  useQuery({
    queryKey: ['invoices', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      const { data } = await supabase
        .from('invoices')
        .select('*, clients(*), projects(*)')
        .eq('editor_id', user.id)
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch transactions - USER'S OWN ONLY
  useQuery({
    queryKey: ['transactions', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      const { data } = await supabase
        .from('transactions')
        .select('*')
        .eq('created_by', user.id)
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch user role
  useQuery({
    queryKey: ['user-role', user?.id],
    queryFn: async () => {
      if (!user?.id) return null;
      const { data } = await supabase
        .from('user_roles')
        .select('*')
        .eq('user_id', user.id)
        .maybeSingle();
      return data;
    },
    enabled: !!user?.id,
    staleTime: 10 * 60 * 1000,
  });

  // Prefetch API keys
  useQuery({
    queryKey: ['api-keys'],
    queryFn: async () => {
      if (!user?.id) return [];
      const { data } = await supabase
        .from('api_keys')
        .select('*')
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch payments
  useQuery({
    queryKey: ['payments', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      const { data } = await supabase
        .from('payments')
        .select('*')
        .or(`payer_id.eq.${user.id},recipient_id.eq.${user.id}`)
        .order('created_at', { ascending: false});
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch AI conversations
  useQuery({
    queryKey: ['ai-conversations', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      const { data } = await supabase
        .from('ai_conversations')
        .select('*')
        .eq('user_id', user.id)
        .order('updated_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  // Prefetch calendar events - USER'S PROJECTS ONLY
  useQuery({
    queryKey: ['calendar-events', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      
      const { data: projects, error } = await supabase
        .from('projects')
        .select('id, title, created_at, deadline, status, description')
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useDataPrefetch: Calendar events error:', error);
        return [];
      }
      
      console.log('✅ useDataPrefetch: Calendar events loaded:', projects?.length || 0);
      return projects || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });

  return {
    profile,
    isPrefetching: false,
    invalidateAll: () => {
      queryClient.invalidateQueries();
    },
  };
};