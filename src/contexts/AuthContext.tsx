import React, { createContext, useContext, useEffect, useState, ReactNode } from 'react';
import { supabase } from '@/integrations/supabase/client';
import type { User as SupabaseUser } from '@supabase/supabase-js';

interface User {
  id: string;
  email: string;
  full_name?: string;
  user_category?: 'editor' | 'client' | 'agency';
  created_at?: string;
}

interface AuthContextType {
  user: User | null;
  isLoading: boolean;
  isAuthenticated: boolean;
  login: (email: string, password: string) => Promise<{ user: any }>;
  signup: (email: string, password: string, metadata?: any) => Promise<{ user: any }>;
  logout: () => Promise<void>;
  refreshUser: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export const useAuth = () => {
  const context = useContext(AuthContext);
  if (context === undefined) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
};

interface AuthProviderProps {
  children: ReactNode;
}

export const AuthProvider: React.FC<AuthProviderProps> = ({ children }) => {
  const [user, setUser] = useState<User | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  const isAuthenticated = !!user;

  const login = async (email: string, password: string) => {
    try {
      console.log('🔧 AuthContext: Starting login with Supabase');
      const { data, error } = await supabase.auth.signInWithPassword({
        email,
        password,
      });
      
      if (error) throw error;
      
      if (data.user) {
        // Get profile data
        const { data: profile } = await supabase
          .from('profiles')
          .select('*')
          .eq('id', data.user.id)
          .single();
        
        const userData: User = {
          id: data.user.id,
          email: data.user.email!,
          full_name: profile?.full_name,
          user_category: profile?.user_category as 'editor' | 'client' | 'agency' | undefined,
          created_at: data.user.created_at,
        };
        
        setUser(userData);
        console.log('🔧 AuthContext: Login successful');
        return { user: userData };
      }
      
      throw new Error('Login failed');
    } catch (error) {
      console.error('🔧 AuthContext: Login failed:', error);
      throw error;
    }
  };

  const signup = async (email: string, password: string, metadata?: any) => {
    try {
      console.log('🔧 AuthContext: Starting signup with Supabase');
      const { data, error } = await supabase.auth.signUp({
        email,
        password,
        options: {
          data: metadata,
          emailRedirectTo: `${window.location.origin}/`,
        },
      });
      
      if (error) throw error;
      
      if (data.user) {
        const userData: User = {
          id: data.user.id,
          email: data.user.email!,
          full_name: metadata?.full_name,
          user_category: metadata?.user_category,
          created_at: data.user.created_at,
        };
        
        setUser(userData);
        console.log('🔧 AuthContext: Signup successful');
        return { user: userData };
      }
      
      throw new Error('Signup failed');
    } catch (error) {
      console.error('🔧 AuthContext: Signup failed:', error);
      throw error;
    }
  };

  const logout = async () => {
    try {
      console.log('🔧 AuthContext: Starting logout');
      await supabase.auth.signOut();
      setUser(null);
    } catch (error) {
      console.error('🔧 AuthContext: Logout failed:', error);
      setUser(null);
    }
  };

  const refreshUser = async () => {
    try {
      const { data: { user: authUser } } = await supabase.auth.getUser();
      
      if (authUser) {
        const { data: profile } = await supabase
          .from('profiles')
          .select('*')
          .eq('id', authUser.id)
          .single();
        
        const userData: User = {
          id: authUser.id,
          email: authUser.email!,
          full_name: profile?.full_name,
          user_category: profile?.user_category as 'editor' | 'client' | 'agency' | undefined,
          created_at: authUser.created_at,
        };
        
        setUser(userData);
      } else {
        setUser(null);
      }
    } catch (error) {
      console.error('🔧 AuthContext: Failed to refresh user:', error);
      setUser(null);
    }
  };

  useEffect(() => {
    let mounted = true;
    
    const initializeAuth = async () => {
      console.log('🔧 AuthContext: Initializing authentication');
      setIsLoading(true);
      
      try {
        console.log('🔧 AuthContext: Using Supabase authentication');
        const { data: { session }, error: sessionError } = await supabase.auth.getSession();
        
        if (sessionError) {
          console.error('❌ AuthContext: Session error:', sessionError);
        }
        
        console.log('🔧 AuthContext: Session data:', session);
        
        if (session?.user && mounted) {
          console.log('🔧 AuthContext: User found in session:', session.user.id);
          
          const { data: profile, error: profileError } = await supabase
            .from('profiles')
            .select('*')
            .eq('id', session.user.id)
            .single();
          
          if (profileError) {
            console.error('❌ AuthContext: Profile error:', profileError);
          }
          
          console.log('🔧 AuthContext: Profile data:', profile);
          
          const userData: User = {
            id: session.user.id,
            email: session.user.email!,
            full_name: profile?.full_name,
            user_category: profile?.user_category as 'editor' | 'client' | 'agency' | undefined,
            created_at: session.user.created_at,
          };
          
          setUser(userData);
          console.log('✅ AuthContext: User session restored successfully');
        } else if (mounted) {
          console.log('🔧 AuthContext: No session found, setting user to null');
          setUser(null);
        }
      } catch (error) {
        console.error('❌ AuthContext: Auth initialization failed:', error);
        if (mounted) {
          setUser(null);
        }
      } finally {
        if (mounted) {
          setIsLoading(false);
        }
      }
    };

    initializeAuth();

    // Listen for auth state changes
    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
      console.log('🔧 AuthContext: Auth state changed:', event);
      
      if (session?.user && mounted) {
        // Use setTimeout to defer Supabase calls to prevent deadlock
        setTimeout(async () => {
          if (!mounted) return;
          
          // Only fetch profile if we don't already have the user or if it's a sign-in event
          if (!user || event === 'SIGNED_IN') {
            try {
              const { data: profile } = await supabase
                .from('profiles')
                .select('*')
                .eq('id', session.user.id)
                .single();
              
              if (mounted) {
                const userData: User = {
                  id: session.user.id,
                  email: session.user.email!,
                  full_name: profile?.full_name,
                  user_category: profile?.user_category as 'editor' | 'client' | 'agency' | undefined,
                  created_at: session.user.created_at,
                };
                
                setUser(userData);
              }
            } catch (error) {
              console.error('🔧 AuthContext: Error fetching profile:', error);
            }
          }
        }, 0);
      } else if (mounted && event === 'SIGNED_OUT') {
        setUser(null);
      }
    });

    return () => {
      mounted = false;
      subscription.unsubscribe();
    };
  }, []);

  const value: AuthContextType = {
    user,
    isLoading,
    isAuthenticated,
    login,
    signup,
    logout,
    refreshUser,
  };

  return (
    <AuthContext.Provider value={value}>
      {children}
    </AuthContext.Provider>
  );
};
