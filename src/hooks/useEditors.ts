import { useState, useEffect } from 'react';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { useAuth } from '@/contexts/AuthContext';

export interface Editor {
  id: string;
  user_id?: string;
  name: string;
  email: string;
  phone?: string;
  skills?: string[];
  hourly_rate?: number;
  created_at?: string;
  updated_at?: string;
}

export const useEditors = () => {
  const [editors, setEditors] = useState<Editor[]>([]);
  const [loading, setLoading] = useState(true);
  const { user } = useAuth();

  const fetchEditors = async () => {
    try {
      setLoading(true);
      const { data: { user } } = await supabase.auth.getUser();
      
      if (!user?.id) {
        setEditors([]);
        setLoading(false);
        return;
      }
      
      // FIXED: Only fetch user's own editors
      const { data, error } = await supabase
        .from('editors')
        .select('*')
        .eq('user_id', user.id)
        .order('created_at', { ascending: false });

      if (error) throw error;
      setEditors(data || []);
    } catch (error: any) {
      console.error('Error fetching editors:', error);
      toast.error('Failed to load editors');
    } finally {
      setLoading(false);
    }
  };

  const createEditor = async (editorData: Omit<Editor, 'id' | 'created_at' | 'updated_at'>) => {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      
      const { data, error } = await supabase
        .from('editors')
        .insert([{ ...editorData, user_id: user?.id }])
        .select()
        .single();

      if (error) throw error;
      
      toast.success('Editor created successfully');
      await fetchEditors();
      return data;
    } catch (error: any) {
      console.error('Error creating editor:', error);
      toast.error(error.message || 'Failed to create editor');
      throw error;
    }
  };

  const updateEditor = async (id: string, editorData: Partial<Editor>) => {
    try {
      const { error } = await supabase
        .from('editors')
        .update(editorData)
        .eq('id', id);

      if (error) throw error;
      
      toast.success('Editor updated successfully');
      await fetchEditors();
    } catch (error: any) {
      console.error('Error updating editor:', error);
      toast.error('Failed to update editor');
      throw error;
    }
  };

  const deleteEditor = async (id: string) => {
    try {
      const { error } = await supabase
        .from('editors')
        .delete()
        .eq('id', id);

      if (error) throw error;
      
      toast.success('Editor deleted successfully');
      await fetchEditors();
    } catch (error: any) {
      console.error('Error deleting editor:', error);
      toast.error('Failed to delete editor');
      throw error;
    }
  };

  useEffect(() => {
    setEditors([]);
    fetchEditors();
  }, [user?.id]);

  return {
    editors,
    loading,
    createEditor,
    updateEditor,
    deleteEditor,
    refetch: fetchEditors,
  };
};