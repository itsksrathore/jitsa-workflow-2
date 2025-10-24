// @ts-nocheck
/**
 * Chat API Client - Backward Compatibility Layer
 * Re-exports methods from main API client
 */

import { apiClient } from './api-client';
import { supabase } from '@/integrations/supabase/client';

class ChatApiClient {
  async getMessages(projectId: string, filters?: any) {
    try {
      // Get conversation_id for this project
      const { data: conversation, error: convError } = await supabase
        .from('conversations')
        .select('id')
        .eq('project_id', projectId)
        .maybeSingle();

      if (convError) {
        console.error('❌ Failed to get conversation for project:', convError);
        return [];
      }

      if (!conversation) {
        console.log('⚠️ No conversation found for project:', projectId);
        // Try to create a conversation for this project
        const { data: newConv, error: createError } = await supabase
          .from('conversations')
          .insert({ 
            project_id: projectId,
            conversation_type: 'project'
          })
          .select('id')
          .single();
        
        if (createError || !newConv) {
          console.error('❌ Failed to create conversation:', createError);
          return [];
        }
        
        console.log('✅ Created new conversation:', newConv.id);
        return []; // Return empty array for new conversation
      }

      console.log('✅ Found conversation:', conversation.id, 'for project:', projectId);
      return apiClient.getMessages(conversation.id);
    } catch (error) {
      console.error('❌ Error in getMessages:', error);
      return [];
    }
  }

  async sendMessage(projectId: string, content: string, options?: any) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    // Get conversation_id for this project
    const { data: conversation, error: convError } = await supabase
      .from('conversations')
      .select('id')
      .eq('project_id', projectId)
      .single();

    if (convError) {
      console.error('Failed to get conversation for project:', convError);
      throw new Error('Failed to get conversation for project');
    }

    return apiClient.createMessage({
      conversation_id: conversation.id,
      sender_id: user.id,
      content,
      message_type: options?.message_type || 'text',
      attachment_url: options?.file_url,
      reply_to_message_id: options?.reply_to_message_id,
    });
  }

  async sendFileMessage(projectId: string, fileUrl: string, fileName: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    // Get conversation_id for this project
    const { data: conversation, error: convError } = await supabase
      .from('conversations')
      .select('id')
      .eq('project_id', projectId)
      .single();

    if (convError) {
      console.error('Failed to get conversation for project:', convError);
      throw new Error('Failed to get conversation for project');
    }

    return apiClient.createMessage({
      conversation_id: conversation.id,
      sender_id: user.id,
      content: fileName,
      message_type: 'file',
      attachment_url: fileUrl,
    });
  }

  async getMessageInfo(messageId: string) {
    return apiClient.getMessageInfo(messageId);
  }

  async deleteMessage(messageId: string) {
    return apiClient.deleteMessage(messageId);
  }

  async reportMessage(messageId: string, reason: string) {
    return apiClient.reportMessage(messageId, reason);
  }

  async reactToMessage(messageId: string, emoji: string) {
    return apiClient.reactToMessage(messageId, emoji);
  }

  async editMessage(messageId: string, content: string) {
    return apiClient.editMessage(messageId, content);
  }

  async pinMessage(messageId: string) {
    return apiClient.pinMessage(messageId);
  }

  async unpinMessage(messageId: string) {
    return apiClient.unpinMessage(messageId);
  }

  async starMessage(messageId: string) {
    return apiClient.starMessage(messageId);
  }

  async unstarMessage(messageId: string) {
    return apiClient.unstarMessage(messageId);
  }

  async forwardMessage(messageId: string, targetProjectId: string) {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    // Get conversation ID for target project
    const { data: conversation, error: convError } = await supabase
      .from('conversations')
      .select('id')
      .eq('project_id', targetProjectId)
      .single();

    if (convError) {
      console.error('Failed to get conversation for target project:', convError);
      throw new Error('Failed to get conversation for target project');
    }

    return apiClient.forwardMessage(messageId, conversation.id, user.id);
  }

  // Added for compatibility
  async getConversations() {
    const { data, error } = await supabase
      .from('conversations')
      .select('*')
      .order('updated_at', { ascending: false });
    if (error) throw error;
    return data || [];
  }

  async sendSystemMessage(projectId: string, data: { content: string; message_type?: string; metadata?: any; }) {
    // Find conversation by project
    const { data: conversation, error: convError } = await supabase
      .from('conversations')
      .select('id')
      .eq('project_id', projectId)
      .single();

    if (convError || !conversation) {
      console.error('Failed to get conversation for project:', convError);
      throw new Error('Failed to get conversation for project');
    }

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('Not authenticated');

    return apiClient.createMessage({
      conversation_id: conversation.id,
      sender_id: user.id,
      content: data.content,
      message_type: data.message_type || 'system',
      metadata: data.metadata || null,
    });
  }
}

// Export singleton instance
export const chatApiClient = new ChatApiClient();
