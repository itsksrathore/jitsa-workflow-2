// @ts-nocheck
/**
 * WebSocket Client - Backward Compatibility Layer
 * Uses Supabase Realtime instead of WebSocket
 */

import { supabase } from '@/integrations/supabase/client';
import type { RealtimeChannel } from '@supabase/supabase-js';

type EventCallback = (data: any) => void;

class WebSocketClient {
  private channels: Map<string, RealtimeChannel> = new Map();
  private eventCallbacks: Map<string, EventCallback[]> = new Map();
  private connected: boolean = false;

  // Connect to a specific project channel
  async connect(projectId?: string) {
    if (projectId) {
      console.log('🔧 WebSocket Client: Connecting to project:', projectId);
      this.subscribeToProject(projectId);
    }
    this.connected = true;
  }

  // Disconnect all channels
  disconnect() {
    this.channels.forEach((channel) => {
      supabase.removeChannel(channel);
    });
    this.channels.clear();
    this.eventCallbacks.clear();
    this.connected = false;
  }

  // Check connection status
  isConnected(): boolean {
    return this.connected;
  }

  // Subscribe to events
  on(event: string, callback: EventCallback) {
    const callbacks = this.eventCallbacks.get(event) || [];
    callbacks.push(callback);
    this.eventCallbacks.set(event, callbacks);
  }

  // Unsubscribe from events
  off(event: string, callback?: EventCallback) {
    if (!callback) {
      this.eventCallbacks.delete(event);
      return;
    }

    const callbacks = this.eventCallbacks.get(event) || [];
    this.eventCallbacks.set(
      event,
      callbacks.filter((cb) => cb !== callback)
    );
  }

  // Emit event to callbacks
  private emit(event: string, data: any) {
    const callbacks = this.eventCallbacks.get(event) || [];
    callbacks.forEach((callback) => callback(data));
  }

  // Subscribe to project updates
  subscribeToProject(projectId: string) {
    const channelName = `project:${projectId}`;
    
    // Remove existing channel if any
    const existingChannel = this.channels.get(channelName);
    if (existingChannel) {
      supabase.removeChannel(existingChannel);
    }

    // Create new channel
    const channel = supabase
      .channel(channelName)
      .on(
        'postgres_changes',
        {
          event: '*',
          schema: 'public',
          table: 'messages',
          filter: `conversation_id=eq.${projectId}`,
        },
        (payload) => {
          console.log('🔧 WebSocket Client: Message change detected:', payload);
          this.emit('message:new', payload.new);
          this.emit('chat:update', { event: 'message:new', data: payload.new });
        }
      )
      .on('broadcast', { event: 'typing' }, (payload) => {
        console.log('🔧 WebSocket Client: Typing indicator received:', payload);
        this.emit('typing', payload.payload);
      })
      .on('broadcast', { event: 'user:presence' }, (payload) => {
        console.log('🔧 WebSocket Client: Presence update received:', payload);
        this.emit('presence:update', payload.payload);
      })
      .on('broadcast', { event: 'message:status' }, (payload) => {
        console.log('🔧 WebSocket Client: Message status received:', payload);
        this.emit('message:status', payload.payload);
      })
      .on('broadcast', { event: 'call:signal' }, (payload) => {
        console.log('🔧 WebSocket Client: Call signal received:', payload);
        this.emit('call:signal', payload.payload);
      })
      .subscribe();

    this.channels.set(channelName, channel);
    console.log('🔧 WebSocket Client: Subscribed to channel:', channelName);
  }

  // Unsubscribe from project
  unsubscribeFromProject(projectId: string) {
    const channelName = `project:${projectId}`;
    const channel = this.channels.get(channelName);
    if (channel) {
      supabase.removeChannel(channel);
      this.channels.delete(channelName);
    }
  }

  // Send typing indicator
  async sendTyping(projectId: string, isTyping: boolean) {
    const channelName = `project:${projectId}`;
    const channel = this.channels.get(channelName);
    if (channel) {
      const { data: { user } } = await supabase.auth.getUser();
      await channel.send({
        type: 'broadcast',
        event: 'typing',
        payload: { userId: user?.id, isTyping },
      });
    }
  }

  // Send method for compatibility with useRealtimeChat
  send(event: string, data: any) {
    console.log('🔧 WebSocket Client: Sending event:', event, data);
    
    // Extract conversation_id from data
    const conversationId = data.conversation_id;
    if (!conversationId) {
      console.error('🔧 WebSocket Client: No conversation_id provided');
      return;
    }

    const channelName = `project:${conversationId}`;
    const channel = this.channels.get(channelName);
    
    if (channel) {
      // Send via Supabase Realtime
      channel.send({
        type: 'broadcast',
        event: event,
        payload: data,
      }).then(() => {
        console.log('✅ WebSocket Client: Event sent successfully:', event);
      }).catch((error) => {
        console.error('❌ WebSocket Client: Failed to send event:', error);
      });
    } else {
      console.warn('⚠️ WebSocket Client: No channel found for conversation:', conversationId);
    }
  }

  // Check if connected
  isConnected(): boolean {
    return this.connected;
  }
}

// Export singleton instance
export const websocketClient = new WebSocketClient();
