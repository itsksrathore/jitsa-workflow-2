import { useState, useEffect } from 'react';
import { websocketClient } from '@/lib/websocket-client';
import { Notification, notificationService } from '@/lib/notifications';
import { useToast } from '@/hooks/use-toast';
import { apiClient } from '@/lib/api-client';
import { useNotifications as usePrefetchedNotifications } from '@/hooks/usePrefetchedData';

export function useNotifications() {
  const { data: prefetchedNotifications = [], isLoading, refetch } = usePrefetchedNotifications();
  const [notifications, setNotifications] = useState<Notification[]>([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const { toast } = useToast();

  // Update local state when prefetched data changes
  useEffect(() => {
    if (prefetchedNotifications.length > 0) {
      setNotifications(prefetchedNotifications as any);
      setUnreadCount(prefetchedNotifications.filter((n: any) => !n.read).length);
    }
  }, [prefetchedNotifications]);

  const loadNotifications = async () => {
    // Use refetch to reload from prefetch
    await refetch();
  };

  const updateUnreadCount = async () => {
    if (!apiClient.isAuthenticated()) return;
    
    try {
      const count = await notificationService.getUnreadCount();
      setUnreadCount(count);
    } catch (error) {
      console.error('🔧 useNotifications: Failed to update unread count:', error);
    }
  };

  useEffect(() => {
    // Connect WebSocket only if authenticated
    if (apiClient.isAuthenticated()) {
      console.log('🔧 useNotifications: Connecting WebSocket for notifications');
      websocketClient.connect();
    }

    // Auto-refresh notifications every 30 seconds if authenticated
    const refreshInterval = setInterval(() => {
      if (apiClient.isAuthenticated()) {
        console.log('🔧 useNotifications: Auto-refreshing notifications');
        refetch();
      }
    }, 30000);

    // Listen for new notifications via WebSocket
    const handleNewNotification = (notification: Notification) => {
      console.log('🔧 useNotifications: New notification received:', notification.title);
      setNotifications((prev) => [notification, ...prev]);
      setUnreadCount((prev) => prev + 1);

      // Show toast for important/critical notifications
      if (notification.priority !== 'info') {
        toast({
          title: notification.title,
          description: notification.message,
          variant: notification.priority === 'critical' ? 'destructive' : 'default',
        });
      }
    };

    const handleNotificationUpdate = (notification: Notification) => {
      console.log('🔧 useNotifications: Notification updated:', notification.id);
      setNotifications((prev) =>
        prev.map((n) => (n.id === notification.id ? notification : n))
      );
      updateUnreadCount();
    };

    const handleNotificationDelete = (data: { id: string }) => {
      console.log('🔧 useNotifications: Notification deleted:', data.id);
      setNotifications((prev) => prev.filter((n) => n.id !== data.id));
      updateUnreadCount();
    };

    websocketClient.on('notification:new', handleNewNotification);
    websocketClient.on('notification:update', handleNotificationUpdate);
    websocketClient.on('notification:delete', handleNotificationDelete);

    return () => {
      clearInterval(refreshInterval);
      websocketClient.off('notification:new', handleNewNotification);
      websocketClient.off('notification:update', handleNotificationUpdate);
      websocketClient.off('notification:delete', handleNotificationDelete);
    };
  }, [toast, refetch]);

  const markAsRead = async (notificationId: string) => {
    const success = await notificationService.markAsRead(notificationId);
    if (success) {
      setNotifications((prev) =>
        prev.map((n) =>
          n.id === notificationId ? { ...n, read: true, read_at: new Date().toISOString() } : n
        )
      );
      setUnreadCount((prev) => Math.max(0, prev - 1));
    }
  };

  const markAllAsRead = async () => {
    const success = await notificationService.markAllAsRead();
    if (success) {
      setNotifications((prev) =>
        prev.map((n) => ({ ...n, read: true, read_at: new Date().toISOString() }))
      );
      setUnreadCount(0);
    }
  };

  const deleteNotification = async (notificationId: string) => {
    const success = await notificationService.delete(notificationId);
    if (success) {
      setNotifications((prev) => prev.filter((n) => n.id !== notificationId));
      updateUnreadCount();
    }
  };

  const deleteAll = async () => {
    const success = await notificationService.deleteAll();
    if (success) {
      setNotifications([]);
      setUnreadCount(0);
    }
  };

  return {
    notifications,
    unreadCount,
    loading: isLoading,
    markAsRead,
    markAllAsRead,
    deleteNotification,
    deleteAll,
    refresh: loadNotifications,
  };
}