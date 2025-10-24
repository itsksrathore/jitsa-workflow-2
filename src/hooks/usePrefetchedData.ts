// @ts-nocheck
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';

/**
 * Custom hooks to access prefetched data
 * These hooks use the same query keys as useDataPrefetch
 * so they get instant cached data instead of fetching again
 */

export const useProfile = () => {
  const { user } = useAuth();
  
  return useQuery({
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
};

export const useProjects = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['projects'],
    queryFn: async () => {
      if (!user?.id) {
        console.log('❌ usePrefetchedData: No user ID');
        return [];
      }
      const { data, error } = await supabase
        .from('projects')
        .select('*')
        .or(`creator_id.eq.${user.id},created_by.eq.${user.id},editor_id.eq.${user.id},client_id.eq.${user.id}`)
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ usePrefetchedData: Projects error:', error);
        console.error('❌ Error details:', JSON.stringify(error));
        return [];
      }
      
      console.log('✅ usePrefetchedData: Projects loaded:', data?.length || 0);
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });
};

export const useClients = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['clients'],
    queryFn: async () => {
      if (!user?.id) {
        console.log('❌ useClients: No user ID - returning empty array');
        return [];
      }
      
      console.log('🔧 useClients: Loading clients for user:', user.id);
      
      // Load clients - RLS will handle filtering based on created_by and relationships
      const { data, error } = await supabase
        .from('clients')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useClients: Error loading clients:', error);
        return [];
      }
      
      console.log('✅ useClients: Loaded clients:', data?.length || 0);
      console.log('🔧 useClients: Clients data:', data);
      return data || [];
    },
    enabled: !!user?.id, // Only enabled when user is authenticated
    staleTime: 5 * 60 * 1000,
  });
};

export const useEditors = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['editors'],
    queryFn: async () => {
      if (!user?.id) {
        console.log('❌ useEditors: No user ID - returning empty array');
        return [];
      }
      
      console.log('🔧 useEditors: Loading editors for user:', user.id);
      
      // Load editors - RLS will handle filtering based on created_by and relationships
      const { data, error } = await supabase
        .from('editors')
        .select('*')
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useEditors: Error loading editors:', error);
        return [];
      }
      
      console.log('✅ useEditors: Loaded editors:', data?.length || 0);
      console.log('🔧 useEditors: Editors data:', data);
      return data || [];
    },
    enabled: !!user?.id, // Only enabled when user is authenticated
    staleTime: 5 * 60 * 1000,
  });
};

export const useNotifications = () => {
  const { user } = useAuth();
  
  return useQuery({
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
};

export const useInvoices = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['invoices'],
    queryFn: async () => {
      if (!user?.id) return [];
      // RLS will handle filtering based on owner_id and relationships
      const { data } = await supabase
        .from('invoices')
        .select('*, clients(*), projects(*)')
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });
};

export const useTransactions = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['transactions'],
    queryFn: async () => {
      if (!user?.id) return [];
      // RLS will handle filtering based on owner_id/created_by and relationships
      const { data } = await supabase
        .from('transactions')
        .select('*')
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });
};

export const usePayments = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['payments', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      // RLS will handle filtering based on owner_id, payer_id, recipient_id, and relationships
      const { data } = await supabase
        .from('payments')
        .select('*')
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });
};

export const useUserRole = () => {
  const { user } = useAuth();
  
  return useQuery({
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
};

// API Keys - For XrozenAI and Admin pages
export const useApiKeys = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['api-keys'],
    queryFn: async () => {
      if (!user?.id) return [];
      // Filter by user_id to only show user's own API keys
      const { data } = await supabase
        .from('api_keys')
        .select('*')
        .eq('user_id', user.id)
        .order('created_at', { ascending: false });
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });
};

// AI Conversations - For XrozenAI page
export const useAIConversations = () => {
  const { user } = useAuth();
  
  return useQuery({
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
};

// Chat messages - Get all messages grouped by project
export const useChatProjectMessages = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['chat-project-messages', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      
      const { data } = await supabase
        .from('messages')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(500);
      
      return data || [];
    },
    enabled: !!user?.id,
    staleTime: 2 * 60 * 1000,
  });
};

// Chat metadata - For ChatList
export const useChatMetadata = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['chat-metadata', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      
      // Filter projects by user - RLS will handle access control
      const { data: projects } = await supabase
        .from('projects')
        .select('id, title')
        .or(`creator_id.eq.${user.id},created_by.eq.${user.id},editor_id.eq.${user.id},client_id.eq.${user.id}`);
      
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
      
      return metadata;
    },
    enabled: !!user?.id,
    staleTime: 1 * 60 * 1000,
  });
};

// Chat messages for specific project - Optimized with prefetch
export const useChatMessages = (projectId: string | null) => {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  
  return useQuery({
    queryKey: ['project-messages', projectId],
    queryFn: async () => {
      if (!projectId) return [];
      
      // First check prefetched data
      const allProjectMessages = queryClient.getQueryData(['all-project-messages', user?.id]) as Record<string, any[]>;
      if (allProjectMessages && allProjectMessages[projectId]) {
        console.log('✅ useChatMessages: Using prefetched messages for project:', projectId);
        return allProjectMessages[projectId];
      }
      
      // Fallback: fetch from database
      console.log('🔄 useChatMessages: Fetching fresh messages for project:', projectId);
      
      try {
        const { data: messages, error } = await supabase
          .from('messages')
          .select('*')
          .eq('project_id', projectId)
          .order('created_at', { ascending: true });
        
        if (error) {
          console.error('❌ useChatMessages: Error:', error.message);
          return [];
        }
        
        console.log('✅ useChatMessages: Loaded', messages?.length || 0, 'messages');
        return messages || [];
      } catch (err: any) {
        console.error('❌ useChatMessages: Exception:', err);
        return [];
      }
    },
    enabled: !!user?.id && !!projectId,
    staleTime: 1 * 60 * 1000,
    initialData: () => {
      // Try to get initial data from cache
      const allProjectMessages = queryClient.getQueryData(['all-project-messages', user?.id]) as Record<string, any[]>;
      if (allProjectMessages && projectId && allProjectMessages[projectId]) {
        return allProjectMessages[projectId];
      }
      return undefined;
    }
  });
};

// Calendar events - For Calendar page
export const useCalendarEvents = () => {
  const { user } = useAuth();
  
  return useQuery({
    queryKey: ['calendar-events', user?.id],
    queryFn: async () => {
      if (!user?.id) return [];
      
      const { data: projects, error } = await supabase
        .from('projects')
        .select('id, title, created_at, deadline, status, description')
        .or(`creator_id.eq.${user.id},created_by.eq.${user.id},editor_id.eq.${user.id},client_id.eq.${user.id}`)
        .order('created_at', { ascending: false });
      
      if (error) {
        console.error('❌ useCalendarEvents: Error:', error);
        return [];
      }
      
      console.log('✅ useCalendarEvents: Loaded', projects?.length || 0, 'events');
      return projects || [];
    },
    enabled: !!user?.id,
    staleTime: 5 * 60 * 1000,
  });
};
