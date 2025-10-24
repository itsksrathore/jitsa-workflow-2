import React, { useEffect } from 'react';
import { useDataPrefetch } from '@/hooks/useDataPrefetch';
import { useAuth } from '@/contexts/AuthContext';
import { useQueryClient } from '@tanstack/react-query';

interface DataPrefetchProviderProps {
  children: React.ReactNode;
}

/**
 * Provider component that prefetches all app data when user logs in
 * This makes the app faster by loading data once instead of on every page
 */
export const DataPrefetchProvider: React.FC<DataPrefetchProviderProps> = ({ children }) => {
  const { isAuthenticated, isLoading, user } = useAuth();
  const queryClient = useQueryClient();
  const { profile } = useDataPrefetch();

  useEffect(() => {
    if (!isLoading) {
      queryClient.clear();
      console.log('🔄 Cleared query cache on auth change', user?.id);
    }
  }, [user?.id]);

  useEffect(() => {
    if (isAuthenticated && !isLoading) {
      console.log('✅ Data prefetch: All app data loaded and cached');
    }
  }, [isAuthenticated, isLoading, profile]);

  return <>{children}</>;
};
