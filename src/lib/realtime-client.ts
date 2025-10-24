/**
 * Supabase Realtime Client
 * Replaces WebSocket client with Supabase Realtime
 */

import { supabase } from '@/integrations/supabase/client';
import type { RealtimeChannel } from '@supabase/supabase-js';

type MessageCallback = (message: any) => void;
type TypingCallback = (data: any) => void;

class RealtimeClient {
  private channels: Map<string, RealtimeChannel> = new Map();
  private messageCallbacks: Map<string, MessageCallback[]> = new Map();
  private typingCallbacks: Map<string, TypingCallback[]> = new Map();

  /**
   * Subscribe to a project's messages
   */
  subscribeToProject(projectId: string) {
    // Unsubscribe if already subscribed
    this.unsubscribeFromProject(projectId);

    const channel = supabase
      .channel(`project:${projectId}`)
      .on(
        'postgres_changes',
        {
          event: 'INSERT',
          schema: 'public',
          table: 'messages',
          filter: `project_id=eq.${projectId}`,
        },
        (payload) => {
          this.handleMessage(projectId, payload.new);
        }
      )
      .on(
        'postgres_changes',
        {
          event: 'UPDATE',
          schema: 'public',
          table: 'messages',
          filter: `project_id=eq.${projectId}`,
        },
        (payload) => {
          this.handleMessage(projectId, payload.new);
        }
      )
      .on('broadcast', { event: 'typing' }, (payload) => {
        this.handleTyping(projectId, payload.payload);
      })
      .subscribe();

    this.channels.set(projectId, channel);
  }

  /**
   * Unsubscribe from a project
   */
  unsubscribeFromProject(projectId: string) {
    const channel = this.channels.get(projectId);
    if (channel) {
      supabase.removeChannel(channel);
      this.channels.delete(projectId);
    }
  }

  /**
   * Send typing indicator
   */
  async sendTyping(projectId: string, userId: string, isTyping: boolean) {
    const channel = this.channels.get(projectId);
    if (channel) {
      await channel.send({
        type: 'broadcast',
        event: 'typing',
        payload: { userId, isTyping },
      });
    }
  }

  /**
   * Listen for new messages
   */
  onMessage(projectId: string, callback: MessageCallback) {
    const callbacks = this.messageCallbacks.get(projectId) || [];
    callbacks.push(callback);
    this.messageCallbacks.set(projectId, callbacks);
  }

  /**
   * Listen for typing indicators
   */
  onTyping(projectId: string, callback: TypingCallback) {
    const callbacks = this.typingCallbacks.get(projectId) || [];
    callbacks.push(callback);
    this.typingCallbacks.set(projectId, callbacks);
  }

  /**
   * Remove message listener
   */
  offMessage(projectId: string, callback: MessageCallback) {
    const callbacks = this.messageCallbacks.get(projectId) || [];
    this.messageCallbacks.set(
      projectId,
      callbacks.filter((cb) => cb !== callback)
    );
  }

  /**
   * Remove typing listener
   */
  offTyping(projectId: string, callback: TypingCallback) {
    const callbacks = this.typingCallbacks.get(projectId) || [];
    this.typingCallbacks.set(
      projectId,
      callbacks.filter((cb) => cb !== callback)
    );
  }

  /**
   * Disconnect all channels
   */
  disconnect() {
    this.channels.forEach((channel) => {
      supabase.removeChannel(channel);
    });
    this.channels.clear();
    this.messageCallbacks.clear();
    this.typingCallbacks.clear();
  }

  private handleMessage(projectId: string, message: any) {
    const callbacks = this.messageCallbacks.get(projectId) || [];
    callbacks.forEach((callback) => callback(message));
  }

  private handleTyping(projectId: string, data: any) {
    const callbacks = this.typingCallbacks.get(projectId) || [];
    callbacks.forEach((callback) => callback(data));
  }
}

// Export singleton instance
export const realtimeClient = new RealtimeClient();

// For backward compatibility
export const websocketClient = realtimeClient;
