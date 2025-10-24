/**
 * Supabase Client - Single Source of Truth
 * All database and API operations use this client
 * Updated: 2025-01-20
 */

import { supabase } from '@/integrations/supabase/client';
import type { User } from '@supabase/supabase-js';

class SupabaseClient {
  // ============= Authentication Methods =============
  
  async getCurrentUser(): Promise<any | null> {
    try {
      const { data: { user }, error } = await supabase.auth.getUser();
      if (error || !user) return null;

      const { data: profile } = await supabase
        .from('profiles')
        .select('*')
        .eq('id', user.id)
        .maybeSingle();

      return profile || user;
    } catch (error) {
      console.error('Error getting current user:', error);
      return null;
    }
  }

  async isAuthenticated(): Promise<boolean> {
    const user = await this.getCurrentUser();
    return !!user;
  }

  getAuthToken(): string | null {
    return localStorage.getItem('sb-access-token') || null;
  }

  async logout() {
    await supabase.auth.signOut();
  }

  async getUserProfile(userId?: string) {
    try {
      const user = userId || (await this.getCurrentUser())?.id;
      if (!user) return null;

      const { data, error } = await supabase
        .from('profiles')
        .select('*, user_roles(role)')
        .eq('id', user)
        .maybeSingle();

      if (error) throw error;
      return data;
    } catch (error) {
      console.error('Error getting user profile:', error);
      return null;
    }
  }

  async getProfile(userId: string) {
    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .eq('id', userId)
      .maybeSingle();
    
    if (error) throw error;
    return data;
  }

  async isAdmin(): Promise<boolean> {
    try {
      const user = await this.getCurrentUser();
      if (!user) return false;

      const { data: role } = await supabase
        .from('user_roles')
        .select('role')
        .eq('user_id', user.id)
        .maybeSingle();

      return role?.role === 'admin';
    } catch {
      return false;
    }
  }

  async getUserRole(userId: string) {
    const { data, error } = await supabase
      .from('profiles')
      .select('user_category')
      .eq('id', userId)
      .maybeSingle();

    if (error) throw error;
    return { role: data?.user_category || 'client' };
  }

  // ============= Project Methods =============
  
  async getProjects(filters?: any) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return [];

    const { data, error } = await supabase
      .from('projects')
      .select('*')
      .or(`creator_id.eq.${user.id},created_by.eq.${user.id},editor_id.eq.${user.id},client_id.eq.${user.id}`)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getProject(projectId: string) {
    const { data, error } = await supabase
      .from('projects')
      .select(`
        *,
        editors:editor_id(name, email, specialty, employment_type),
        clients:client_id(name, email, company, employment_type)
      `)
      .eq('id', projectId)
      .maybeSingle();

    if (error) throw error;
    
    if (!data) return null;
    
    const project: any = data;
    if (project.editors && typeof project.editors === 'object' && 'name' in project.editors) {
      project.editor_name = project.editors.name;
      project.editor_email = project.editors.email;
      project.editor_specialty = project.editors.specialty;
      project.editor_employment_type = project.editors.employment_type;
    }
    if (project.clients && typeof project.clients === 'object' && 'name' in project.clients) {
      project.client_name = project.clients.name;
      project.client_email = project.clients.email;
      project.client_company = project.clients.company;
      project.client_employment_type = project.clients.employment_type;
    }
    
    return project;
  }

  async getSubProjects(parentProjectId: string) {
    const { data, error } = await (supabase as any)
      .from('projects')
      .select(`
        *,
        editors:editor_id(name, email, specialty, employment_type),
        clients:client_id(name, email, company, employment_type)
      `)
      .eq('parent_project_id', parentProjectId)
      .eq('is_subproject', true)
      .order('created_at', { ascending: false });

    if (error) throw error;
    
    return (data || []).map((project: any) => {
      if (project.editors && typeof project.editors === 'object' && 'name' in project.editors) {
        project.editor_name = project.editors.name;
        project.editor_email = project.editors.email;
        project.editor_specialty = project.editors.specialty;
        project.editor_employment_type = project.editors.employment_type;
      }
      if (project.clients && typeof project.clients === 'object' && 'name' in project.clients) {
        project.client_name = project.clients.name;
        project.client_email = project.clients.email;
        project.client_company = project.clients.company;
        project.client_employment_type = project.clients.employment_type;
      }
      return project;
    });
  }

  async updateProject(projectId: string, updateData: any) {
    const { data, error } = await supabase
      .from('projects')
      .update(updateData)
      .eq('id', projectId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async getMySharedProjects() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return [];

    const { data, error } = await (supabase as any)
      .from('project_shares')
      .select(`
        project_id, 
        access_level, 
        projects(
          id,
          title,
          description,
          status,
          deadline,
          created_at,
          updated_at,
          project_type
        )
      `)
      .eq('shared_with_user_id', user.id);

    if (error) throw error;
    return data?.map((share: any) => share.projects) || [];
  }

  // ============= Chat Methods =============
  
  async getConversationForProject(projectId: string) {
    try {
      const { data, error } = await (supabase as any)
        .from('conversations')
        .select('id')
        .eq('project_id', projectId)
        .maybeSingle();

      if (error) throw error;

      if (!data) {
        const { data: newConv, error: createError } = await (supabase as any)
          .from('conversations')
          .insert({ 
            project_id: projectId,
            conversation_type: 'project'
          })
          .select('id')
          .maybeSingle();
        
        if (createError) throw createError;
        return { data: newConv, error: null };
      }

      return { data, error: null };
    } catch (error) {
      console.error('Error in getConversationForProject:', error);
      throw error;
    }
  }

  async getProjectChatMembers(projectId: string) {
    const { data, error } = await (supabase as any)
      .from('project_chat_members')
      .select('*')
      .eq('project_id', projectId);

    if (error) throw error;
    return data || [];
  }

  async hasChatAccess(projectId: string) {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return false;

      const { data: project } = await (supabase as any)
        .from('projects')
        .select('creator_id, editor_id, client_id')
        .eq('id', projectId)
        .maybeSingle();

      if (!project) return false;

      const isProjectMember = user.id === project.creator_id || 
                             user.id === project.editor_id || 
                             user.id === project.client_id;

      if (isProjectMember) return true;

      const { data: chatMember } = await (supabase as any)
        .from('project_chat_members')
        .select('*')
        .eq('project_id', projectId)
        .eq('user_id', user.id)
        .eq('is_active', true)
        .maybeSingle();

      return !!chatMember;
    } catch (error) {
      console.error('Error checking chat access:', error);
      return false;
    }
  }

  async getChatAccessStatus(projectId: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return { has_access: false };

    const { data: project } = await (supabase as any)
      .from('projects')
      .select('creator_id, editor_id, client_id')
      .eq('id', projectId)
      .maybeSingle();

    if (!project) return { has_access: false };

    const isProjectMember = user.id === project.creator_id || 
                           user.id === project.editor_id || 
                           user.id === project.client_id;

    if (isProjectMember) {
      return { has_access: true, is_project_member: true };
    }

    const { data: chatMember } = await (supabase as any)
      .from('project_chat_members')
      .select('*')
      .eq('project_id', projectId)
      .eq('user_id', user.id)
      .eq('is_active', true)
      .maybeSingle();

    const { data: joinRequest } = await (supabase as any)
      .from('chat_join_requests')
      .select('*')
      .eq('project_id', projectId)
      .eq('user_id', user.id)
      .eq('status', 'pending')
      .maybeSingle();

    return { 
      has_access: !!chatMember, 
      is_project_member: false,
      needs_request: !chatMember && !joinRequest,
      has_pending_request: !!joinRequest,
      request_status: (joinRequest as any)?.status || null
    };
  }

  async joinProjectChat(arg: string | { project_id: string; share_id?: string; guest_name?: string }) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const projectId = typeof arg === 'string' ? arg : arg.project_id;

    const isProjectMember = await this.hasChatAccess(projectId);
    if (isProjectMember) return { success: true };

    if (typeof arg === 'object') {
      const { error } = await (supabase as any)
        .from('project_chat_members')
        .insert({ project_id: projectId, user_id: user.id, is_active: true });
      if (error) throw error;
      return { success: true };
    }

    throw new Error('You need to request access to join this chat');
  }

  async requestChatAccess(projectId: string, message?: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { data, error } = await (supabase as any)
      .from('chat_join_requests')
      .insert({
        project_id: projectId,
        user_id: user.id,
        message: message || 'Requesting access to project chat',
        status: 'pending'
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async getChatJoinRequests(projectId: string) {
    const { data, error } = await (supabase as any)
      .from('chat_join_requests')
      .select('*')
      .eq('project_id', projectId)
      .eq('status', 'pending')
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async approveChatJoinRequest(requestId: string) {
    const { data: request, error: fetchError } = await (supabase as any)
      .from('chat_join_requests')
      .select('*')
      .eq('id', requestId)
      .maybeSingle();

    if (fetchError || !request) throw fetchError || new Error('Request not found');

    await (supabase as any)
      .from('project_chat_members')
      .insert({
        project_id: (request as any).project_id,
        user_id: (request as any).user_id,
        is_active: true
      });

    const { error } = await (supabase as any)
      .from('chat_join_requests')
      .update({ status: 'approved' })
      .eq('id', requestId);

    if (error) throw error;
  }

  async rejectChatJoinRequest(requestId: string) {
    const { error } = await (supabase as any)
      .from('chat_join_requests')
      .update({ status: 'rejected' })
      .eq('id', requestId);

    if (error) throw error;
  }

  async removeChatMember(projectId: string, memberId: string) {
    const { error } = await (supabase as any)
      .from('project_chat_members')
      .delete()
      .eq('project_id', projectId)
      .eq('user_id', memberId);

    if (error) throw error;
  }

  async markProjectAsRead(projectId: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;

    await (supabase as any)
      .from('messages')
      .update({ read_status: true })
      .eq('project_id', projectId)
      .neq('sender_id', user.id);
  }

  async getUnreadCounts() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return { projects: [], total_unread: 0 };

    // Get all conversations with their projects
    const { data: conversations, error: convError } = await (supabase as any)
      .from('conversations')
      .select('id, project_id')
      .not('project_id', 'is', null);

    if (convError) {
      console.error('Error fetching conversations:', convError);
      return { projects: [], total_unread: 0 };
    }

    if (!conversations || conversations.length === 0) {
      return { projects: [], total_unread: 0 };
    }

    // For each conversation, get last message and unread count
    const projectData = await Promise.all(
      conversations.map(async (conv: any) => {
        // Get last message
        const { data: lastMessage } = await (supabase as any)
          .from('messages')
          .select('content, created_at, sender_id, message_type')
          .eq('conversation_id', conv.id)
          .order('created_at', { ascending: false })
          .limit(1)
          .maybeSingle();

        // Get unread count
        const { data: unreadMessages } = await (supabase as any)
          .from('messages')
          .select('id')
          .eq('conversation_id', conv.id)
          .eq('read_status', false)
          .neq('sender_id', user.id);

        // Format last message preview
        let messagePreview = 'No messages yet';
        if (lastMessage) {
          if (lastMessage.message_type === 'file') {
            messagePreview = '📎 File';
          } else if (lastMessage.message_type === 'system') {
            messagePreview = lastMessage.content;
          } else {
            messagePreview = lastMessage.content?.substring(0, 50) || 'Message';
          }
        }

        return {
          project_id: conv.project_id,
          unread_count: unreadMessages?.length || 0,
          last_message_preview: messagePreview,
          last_message_at: lastMessage?.created_at || null
        };
      })
    );

    const totalUnread = projectData.reduce((sum, p) => sum + p.unread_count, 0);

    return {
      projects: projectData,
      total_unread: totalUnread
    };
  }

  // ============= AI Methods =============
  
  async getAIConversations() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return [];

    const { data, error } = await (supabase as any)
      .from('ai_conversations')
      .select('*')
      .eq('user_id', user.id)
      .order('updated_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getAIMessages(conversationId: string) {
    const { data, error } = await (supabase as any)
      .from('ai_messages')
      .select('*')
      .eq('conversation_id', conversationId)
      .order('created_at', { ascending: true });

    if (error) throw error;
    return data || [];
  }

  async chatWithAI(message: string, conversationId?: string, history?: any[]) {
    const response = await supabase.functions.invoke('xrozen-ai', {
      body: {
        message,
        conversationId,
        history
      }
    });

    if (response.error) throw response.error;
    return response.data;
  }

  // ============= Video Version Methods =============

  async getVideoVersions(projectId: string) {
    const { data, error } = await (supabase as any)
      .from('video_versions')
      .select('*')
      .eq('project_id', projectId)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async createVideoVersion(projectId: string, versionData: any) {
    // Get current max version number for this project
    const { data: existingVersions } = await (supabase as any)
      .from('video_versions')
      .select('version_number')
      .eq('project_id', projectId)
      .order('version_number', { ascending: false })
      .limit(1);

    const nextVersionNumber = existingVersions && existingVersions.length > 0 
      ? (existingVersions[0].version_number + 1) 
      : 1;

    // Current user for creator attribution
    const { data: { user } } = await supabase.auth.getUser();

    const { data, error } = await (supabase as any)
      .from('video_versions')
      .insert({
        project_id: projectId,
        version_number: nextVersionNumber,
        ...versionData,
        approval_status: 'pending'
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async updateVideoVersion(projectId: string, versionId: string, updateData: any) {
    const { data, error } = await (supabase as any)
      .from('video_versions')
      .update(updateData)
      .eq('id', versionId)
      .eq('project_id', projectId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async deleteVideoVersion(projectId: string, versionId: string) {
    const { error } = await (supabase as any)
      .from('video_versions')
      .delete()
      .eq('id', versionId)
      .eq('project_id', projectId);

    if (error) throw error;
  }

  async getVideoFeedback(versionId: string) {
    const { data, error } = await (supabase as any)
      .from('video_feedback')
      .select('*')
      .eq('version_id', versionId)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async createVideoFeedback(versionId: string, feedbackData: any) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { data, error } = await (supabase as any)
      .from('video_feedback')
      .insert({
        version_id: versionId,
        user_id: user.id,
        ...feedbackData
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async updateVideoFeedback(feedbackId: string, updateData: any) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    // If updating comment text, preserve edit history
    if (updateData.comment_text) {
      // Get current feedback to add to edit history
      const { data: currentFeedback } = await (supabase as any)
        .from('video_feedback')
        .select('comment_text, edit_history, user_id')
        .eq('id', feedbackId)
        .maybeSingle();

      // Check if user owns this feedback
      if (currentFeedback && currentFeedback.user_id !== user.id) {
        throw new Error('You can only edit your own feedback');
      }

      if (currentFeedback) {
        let editHistory = [];
        try {
          editHistory = currentFeedback.edit_history ? JSON.parse(currentFeedback.edit_history) : [];
        } catch (e) {
          editHistory = [];
        }

        // Add current version to history
        editHistory.push({
          previousText: currentFeedback.comment_text,
          editedAt: new Date().toISOString()
        });

        updateData.edit_history = JSON.stringify(editHistory);
        updateData.updated_at = new Date().toISOString();
      }
    }

    const { data, error } = await (supabase as any)
      .from('video_feedback')
      .update(updateData)
      .eq('id', feedbackId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async deleteVideoFeedback(feedbackId: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    // Check if user owns this feedback
    const { data: feedback } = await (supabase as any)
      .from('video_feedback')
      .select('user_id')
      .eq('id', feedbackId)
      .maybeSingle();

    if (feedback && feedback.user_id !== user.id) {
      throw new Error('You can only delete your own feedback');
    }

    const { error } = await (supabase as any)
      .from('video_feedback')
      .delete()
      .eq('id', feedbackId);

    if (error) throw error;
  }

  async getProjectFeedbackSummary(projectId: string) {
    const versions = await this.getVideoVersions(projectId);
    const summary: any = {
      total_versions: versions.length,
      approved: 0,
      pending: 0,
      corrections_needed: 0,
      rejected: 0
    };

    versions.forEach((version: any) => {
      const status = version.approval_status || 'pending';
      summary[status] = (summary[status] || 0) + 1;
    });

    return summary;
  }

  // ============= Invoice Methods =============

  async getInvoice(invoiceId: string) {
    const { data, error } = await (supabase as any)
      .from('invoices')
      .select('*')
      .eq('id', invoiceId)
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async getInvoiceItems(invoiceId: string) {
    const { data, error } = await (supabase as any)
      .from('invoice_items')
      .select('*')
      .eq('invoice_id', invoiceId);

    if (error) throw error;
    return data || [];
  }

  async createInvoice(invoiceData: any) {
    const { data, error } = await (supabase as any)
      .from('invoices')
      .insert(invoiceData)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async updateInvoice(invoiceId: string, updateData: any) {
    const { data, error } = await (supabase as any)
      .from('invoices')
      .update(updateData)
      .eq('id', invoiceId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async addInvoiceItem(invoiceId: string, itemData: any) {
    const { data, error } = await (supabase as any)
      .from('invoice_items')
      .insert({
        invoice_id: invoiceId,
        ...itemData
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async getTransactions(filters?: any) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return [];

    let query = (supabase as any)
      .from('transactions')
      .select('*')
      .eq('created_by', user.id)
      .order('created_at', { ascending: false });

    if (filters?.type && filters.type !== 'all') {
      query = query.eq('transaction_type', filters.type);
    }

    if (filters?.startDate) {
      query = query.gte('created_at', filters.startDate);
    }

    if (filters?.endDate) {
      query = query.lte('created_at', filters.endDate);
    }

    const { data, error } = await query;
    if (error) throw error;
    return data || [];
  }

  async createTransaction(transactionData: any) {
    const { data, error } = await (supabase as any)
      .from('transactions')
      .insert(transactionData)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async deleteInvoice(invoiceId: string) {
    const { error } = await (supabase as any)
      .from('invoices')
      .delete()
      .eq('id', invoiceId);

    if (error) throw error;
  }

  async getPaymentHistory(invoiceId: string) {
    // Use transactions table instead of payment_history which doesn't exist
    const { data, error } = await (supabase as any)
      .from('transactions')
      .select('*')
      .eq('invoice_id', invoiceId)
      .eq('transaction_type', 'payment')
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getEditors() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.log('❌ getEditors: User not authenticated');
      return [];
    }
    
    // Load editors - RLS will handle filtering
    const { data, error } = await supabase
      .from('editors')
      .select('*')
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getEditor(editorId: string) {
    const { data, error } = await supabase
      .from('editors')
      .select('*')
      .eq('id', editorId)
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  // ============= Project Share Methods =============

  async getProjectShares(projectId: string) {
    const { data, error } = await (supabase as any)
      .from('project_shares')
      .select('*')
      .eq('project_id', projectId)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async createProjectShare(shareData: any) {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) throw new Error('Not authenticated');

      const { project_id, can_view, can_edit, can_chat, access_level, shared_with_user_id } = shareData || {};

      if (!project_id) {
        throw new Error('project_id is required');
      }

      // Derive access_level from boolean permissions
      let derivedLevel = access_level as string | undefined;
      if (!derivedLevel) {
        if (can_edit) derivedLevel = 'edit';
        else if (can_chat) derivedLevel = 'chat';
        else derivedLevel = 'view';
      }

      // Generate unique share token
      const shareToken = crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(36).slice(2, 11)}`;

      // Build payload matching Supabase schema
      const payload: any = {
        project_id,
        shared_by: user.id,
        access_level: derivedLevel,
        is_active: true,
        share_token: shareToken,
      };

      if (shared_with_user_id) {
        payload.shared_with_user_id = shared_with_user_id;
      }

      console.log('🔧 Creating project share with payload:', payload);

      const { data, error } = await (supabase as any)
        .from('project_shares')
        .insert(payload)
        .select()
        .maybeSingle();

      if (error) {
        console.error('❌ Error creating project share:', error);
        throw new Error(error.message || 'Failed to create share link');
      }

      console.log('✅ Project share created successfully:', data);
      return data;
    } catch (error: any) {
      console.error('❌ Exception in createProjectShare:', error);
      throw error;
    }
  }

  async updateProjectShare(shareId: string, updateData: any) {
    const { data, error } = await (supabase as any)
      .from('project_shares')
      .update(updateData)
      .eq('id', shareId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async deleteProjectShare(shareId: string) {
    const { error } = await (supabase as any)
      .from('project_shares')
      .delete()
      .eq('id', shareId);

    if (error) throw error;
  }

  async getProjectShareAccessLogs(shareId: string) {
    const { data, error } = await (supabase as any)
      .from('project_share_access_logs')
      .select('*')
      .eq('share_id', shareId)
      .order('accessed_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getProjectShareByToken(shareToken: string) {
    try {
      console.log('🔍 getProjectShareByToken: Fetching share for token:', shareToken);
      
      // First get the share data
      const { data: shareData, error: shareError } = await (supabase as any)
        .from('project_shares')
        .select('*')
        .eq('share_token', shareToken)
        .maybeSingle();

      console.log('🔍 getProjectShareByToken: Share data:', { shareData, shareError });

      if (shareError) throw shareError;
      if (!shareData) {
        console.log('🔍 getProjectShareByToken: No share data found for token:', shareToken);
        return null;
      }

      // Then get the project data separately
      const { data: projectData, error: projectError } = await (supabase as any)
        .from('projects')
        .select(`
          id,
          title,
          description,
          status,
          deadline,
          created_at,
          updated_at,
          project_type,
          creator_id,
          created_by
        `)
        .eq('id', shareData.project_id)
        .maybeSingle();

      console.log('🔍 getProjectShareByToken: Project data:', { projectData, projectError });

      if (projectError) throw projectError;
      if (!projectData) {
        console.log('🔍 getProjectShareByToken: No project data found for project_id:', shareData.project_id);
        return null;
      }

      // Combine the data
      const result = {
        ...shareData,
        project: projectData,
        can_view: true, // Always true
        can_edit: ['edit', 'chat', 'admin', 'owner'].includes(shareData.access_level || 'view'),
        can_chat: ['edit', 'chat', 'admin', 'owner'].includes(shareData.access_level || 'view') // Edit level also includes chat
      };
      
      console.log('🔍 getProjectShareByToken: Access level:', shareData.access_level);
      console.log('🔍 getProjectShareByToken: Can edit:', result.can_edit);
      console.log('🔍 getProjectShareByToken: Can chat:', result.can_chat);
      console.log('🔍 getProjectShareByToken: Final result:', result);
      return result;
    } catch (error) {
      console.error('Error fetching share by token:', error);
      throw error;
    }
  }

  async logShareAccess(shareToken: string, accessData: any) {
    try {
      // First get the share ID from token
      const shareInfo = await this.getProjectShareByToken(shareToken);
      if (!shareInfo) {
        console.log('Share token not found or inactive:', shareToken);
        return;
      }

      const { data: { user } } = await supabase.auth.getUser();
      
      const payload: any = {
        share_id: shareInfo.id,
        user_agent: accessData.user_agent || navigator.userAgent,
        accessed_at: new Date().toISOString(),
      };

      if (user) {
        payload.user_id = user.id;
      } else if (accessData.guest_identifier) {
        payload.guest_identifier = accessData.guest_identifier;
      }

      const { error } = await (supabase as any)
        .from('project_share_access_logs')
        .insert(payload);

      if (error) {
        console.error('Error logging share access:', error);
      }
    } catch (error) {
      console.error('Exception in logShareAccess:', error);
      // Don't throw - logging shouldn't break the app
    }
  }

  async getSharedVersionDetails(shareToken: string, versionId: string) {
    // First verify the share token is valid
    const shareData = await this.getProjectShareByToken(shareToken);
    if (!shareData || !shareData.is_active) {
      throw new Error('Invalid or inactive share link');
    }

    // Get version details
    const { data: version, error: versionError } = await (supabase as any)
      .from('video_versions')
      .select(`
        id,
        project_id,
        version_number,
        thumbnail_url,
        notes,
        duration,
        file_size,
        approval_status,
        feedback,
        is_approved,
        created_at,
        updated_at,
        preview_url,
        final_url,
        file_url
      `)
      .eq('id', versionId)
      .eq('project_id', shareData.project_id)
      .maybeSingle();

    if (versionError) throw versionError;
    if (!version) throw new Error('Version not found');

    // Get project details
    const { data: project, error: projectError } = await (supabase as any)
      .from('projects')
      .select(`
        id,
        title,
        description,
        status,
        deadline,
        created_at,
        updated_at,
        project_type
      `)
      .eq('id', shareData.project_id)
      .maybeSingle();

    if (projectError) throw projectError;

    return {
      ...version,
      project
    };
  }

  async getSharedProjectVersions(shareToken: string) {
    // First verify the share token is valid
    const shareData = await this.getProjectShareByToken(shareToken);
    if (!shareData || !shareData.is_active) {
      throw new Error('Invalid or inactive share link');
    }

    const { data, error } = await (supabase as any)
      .from('video_versions')
      .select(`
        id,
        project_id,
        version_number,
        thumbnail_url,
        notes,
        duration,
        file_size,
        approval_status,
        feedback,
        is_approved,
        created_at,
        updated_at,
        preview_url,
        final_url,
        file_url
      `)
      .eq('project_id', shareData.project_id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getSharedVersionFeedback(shareToken: string, versionId: string) {
    // First verify the share token is valid
    const shareData = await this.getProjectShareByToken(shareToken);
    if (!shareData || !shareData.is_active) {
      throw new Error('Invalid or inactive share link');
    }

    const { data, error } = await (supabase as any)
      .from('video_feedback')
      .select(`
        id,
        version_id,
        timestamp_seconds,
        comment_text,
        is_resolved,
        created_at,
        updated_at,
        parent_id
      `)
      .eq('version_id', versionId)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  // ================================
  // ACCESS REQUEST METHODS
  // ================================

  async createAccessRequest(requestData: {
    project_id: string;
    share_token: string;
    requester_user_id: string;
    requester_email?: string;
    requester_name?: string;
    requested_access_level: string;
    message?: string;
  }) {
    const { data, error } = await (supabase as any)
      .from('project_access_requests')
      .insert({
        ...requestData,
        status: 'pending',
        created_at: new Date().toISOString(),
      })
      .select()
      .single();

    if (error) throw error;
    return data;
  }

  async getProjectAccessRequests(projectId: string) {
    const { data, error } = await (supabase as any)
      .from('project_access_requests')
      .select('*, project:projects(name)')
      .eq('project_id', projectId)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getAllAccessRequests() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return [];
    
    const { data, error } = await (supabase as any)
      .from('project_access_requests')
      .select('*, project:projects(name)')
      .eq('requester_user_id', user.id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async getMyAccessRequests() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { data, error } = await (supabase as any)
      .from('project_access_requests')
      .select('*, project:projects(name)')
      .eq('requester_user_id', user.id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }

  async updateAccessRequest(requestId: string, updateData: {
    status?: 'approved' | 'rejected';
    reviewed_at?: string;
  }) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.error('❌ updateAccessRequest: User not authenticated');
      throw new Error('Authentication required to update access requests');
    }

    console.log('🔧 updateAccessRequest: Updating request:', requestId, 'for user:', user.id);

    const { data, error } = await (supabase as any)
      .from('project_access_requests')
      .update({
        ...updateData,
        reviewed_by: user.id,
        updated_at: new Date().toISOString(),
      })
      .eq('id', requestId)
      .select()
      .single();

    if (error) {
      console.error('❌ updateAccessRequest: Error updating request:', error);
      throw error;
    }

    console.log('✅ updateAccessRequest: Request updated successfully:', data);
    return data;
  }

  async addSharedProjectFeedback(feedbackData: any) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    // Verify share token
    const shareData = await this.getProjectShareByToken(feedbackData.share_token);
    if (!shareData || !shareData.is_active) {
      throw new Error('Invalid or inactive share link');
    }

    // Check permissions
    if (!shareData.can_edit) {
      throw new Error('You do not have permission to add feedback');
    }

    const { data, error } = await (supabase as any)
      .from('video_feedback')
      .insert({
        version_id: feedbackData.version_id,
        user_id: user.id,
        comment_text: feedbackData.comment_text,
        timestamp_seconds: feedbackData.timestamp_seconds,
        parent_id: feedbackData.parent_id || null
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  // ============= Admin Methods =============

  async getTables() {
    try {
      const { data, error } = await (supabase as any).rpc('get_all_tables');
      if (error) {
        console.error('RPC get_all_tables error:', error);
        // Fallback: return known tables if RPC fails
        return [
          { table_name: 'profiles', row_count: 0 },
          { table_name: 'projects', row_count: 0 },
          { table_name: 'messages', row_count: 0 },
          { table_name: 'payments', row_count: 0 },
          { table_name: 'invoices', row_count: 0 },
          { table_name: 'editors', row_count: 0 },
          { table_name: 'clients', row_count: 0 },
          { table_name: 'video_versions', row_count: 0 },
          { table_name: 'conversations', row_count: 0 }
        ];
      }
      return data || [];
    } catch (error) {
      console.error('Error getting tables:', error);
      return [];
    }
  }

  async getTableSchema(tableName: string) {
    try {
      const { data, error } = await (supabase as any).rpc('get_table_schema', { 
        table_name: tableName 
      });
      if (error) {
        console.error('RPC get_table_schema error:', error);
        // Fallback: return basic schema info
        return {
          columns: [
            { name: 'id', type: 'uuid', nullable: 'NO', pk: 1, dflt_value: null },
            { name: 'created_at', type: 'timestamp', nullable: 'YES', pk: 0, dflt_value: 'now()' }
          ],
          indexes: [],
          foreignKeys: []
        };
      }
      return {
        columns: data || [],
        indexes: [],
        foreignKeys: []
      };
    } catch (error) {
      console.error('Error getting table schema:', error);
      return {
        columns: [],
        indexes: [],
        foreignKeys: []
      };
    }
  }

  async getTableData(tableName: string, limit = 100) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return [];
    
    // For sensitive tables, add user filtering
    const sensitiveTables = ['projects', 'clients', 'editors', 'invoices', 'transactions', 'video_versions', 'video_feedback', 'messages', 'conversations', 'notifications', 'project_access_requests'];
    
    let query = (supabase as any)
      .from(tableName)
      .select('*')
      .limit(limit);
    
    // Add user filtering for sensitive tables
    if (sensitiveTables.includes(tableName)) {
      if (tableName === 'projects') {
        query = query.or(`creator_id.eq.${user.id},created_by.eq.${user.id},editor_id.eq.${user.id},client_id.eq.${user.id}`);
      } else if (tableName === 'clients') {
        // RLS will handle client filtering based on created_by and relationships
        // No additional filter needed
      } else if (tableName === 'editors') {
        // RLS will handle editor filtering based on created_by and relationships
        // No additional filter needed
      } else if (tableName === 'invoices') {
        query = query.eq('editor_id', user.id);
      } else if (tableName === 'transactions') {
        query = query.eq('created_by', user.id);
      } else if (tableName === 'video_versions' || tableName === 'video_feedback') {
        // These need project-based filtering
        query = query.in('project_id', 
          (await this.getProjects()).map(p => p.id)
        );
      } else if (tableName === 'messages') {
        query = query.eq('sender_id', user.id);
      } else if (tableName === 'conversations') {
        query = query.eq('user_id', user.id);
      } else if (tableName === 'notifications') {
        query = query.eq('user_id', user.id);
      } else if (tableName === 'project_access_requests') {
        query = query.eq('requester_user_id', user.id);
      }
    }
    
    const { data, error } = await query;
    if (error) throw error;
    return data || [];
  }

  async executeQuery(query: string) {
    // For security, we don't allow arbitrary queries
    // This would need proper implementation with RLS
    throw new Error('Direct query execution not supported for security reasons');
  }

  // ============= Message Methods =============

  async getMessages(conversationId: string) {
    const { data, error } = await (supabase as any)
      .from('messages')
      .select('*')
      .eq('conversation_id', conversationId)
      .order('created_at', { ascending: true });

    if (error) throw error;
    
    if (data && data.length > 0) {
      const senderIds = [...new Set(data.map((msg: any) => msg.sender_id))] as string[];
      const { data: profiles } = await supabase
        .from('profiles')
        .select('id, full_name, email')
        .in('id', senderIds as readonly string[]);
      
      const profileMap = new Map(profiles?.map(p => [p.id, p]) || []);
      
      return data.map((msg: any) => ({
        ...msg,
        sender: profileMap.get(msg.sender_id) || { full_name: 'Unknown', email: '' }
      }));
    }
    
    return data || [];
  }

  async createMessage(messageData: any) {
    const { data, error } = await supabase
      .from('messages')
      .insert(messageData)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async getMessageInfo(messageId: string) {
    const { data, error } = await (supabase as any)
      .from('message_read_receipts')
      .select('*, profiles(full_name, email)')
      .eq('message_id', messageId);

    if (error) throw error;
    return data || [];
  }

  async deleteMessage(messageId: string) {
    const { error } = await supabase
      .from('messages')
      .delete()
      .eq('id', messageId);

    if (error) throw error;
  }

  async reportMessage(messageId: string, reason: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { data, error } = await (supabase as any)
      .from('message_reports')
      .insert({
        message_id: messageId,
        reported_by: user.id,
        reason
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async reactToMessage(messageId: string, emoji: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { data, error } = await (supabase as any)
      .from('message_reactions')
      .insert({
        message_id: messageId,
        user_id: user.id,
        emoji
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async editMessage(messageId: string, content: string) {
    const { data, error } = await supabase
      .from('messages')
      .update({ 
        content,
        is_edited: true,
        edited_at: new Date().toISOString()
      })
      .eq('id', messageId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async pinMessage(messageId: string) {
    const { data, error } = await (supabase as any)
      .from('messages')
      .update({ is_pinned: true })
      .eq('id', messageId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async unpinMessage(messageId: string) {
    const { data, error } = await (supabase as any)
      .from('messages')
      .update({ is_pinned: false })
      .eq('id', messageId)
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async starMessage(messageId: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { data, error } = await (supabase as any)
      .from('starred_messages')
      .insert({
        message_id: messageId,
        user_id: user.id
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async unstarMessage(messageId: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    const { error } = await (supabase as any)
      .from('starred_messages')
      .delete()
      .eq('message_id', messageId)
      .eq('user_id', user.id);

    if (error) throw error;
  }

  async forwardMessage(messageId: string, targetConversationId: string, senderId: string) {
    const { data: originalMessage } = await (supabase as any)
      .from('messages')
      .select('content, message_type, attachment_url')
      .eq('id', messageId)
      .maybeSingle();

    if (!originalMessage) throw new Error('Original message not found');

    const { data, error } = await (supabase as any)
      .from('messages')
      .insert({
        conversation_id: targetConversationId,
        sender_id: senderId,
        content: originalMessage.content,
        message_type: originalMessage.message_type,
        attachment_url: originalMessage.attachment_url,
        forwarded_from_message_id: messageId
      })
      .select()
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  // ============= Client Methods =============
  
  async getClient(clientId: string) {
    const { data, error } = await supabase
      .from('clients')
      .select('*')
      .eq('id', clientId)
      .maybeSingle();

    if (error) throw error;
    return data;
  }

  async getClients() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.log('❌ getClients: User not authenticated');
      return [];
    }
    
    // Load clients - RLS will handle filtering
    const { data, error } = await supabase
      .from('clients')
      .select('*')
      .order('created_at', { ascending: false });

    if (error) throw error;
    return data || [];
  }
}

// Export singleton instance
export const supabaseClient = new SupabaseClient();

// For backward compatibility
export const apiClient = supabaseClient;
