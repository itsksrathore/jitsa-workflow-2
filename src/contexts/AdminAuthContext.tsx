import { createContext, useContext, useState, useEffect, ReactNode } from 'react';
import { useNavigate } from 'react-router-dom';
import { supabase } from '@/integrations/supabase/client';
import { isAdmin } from '@/lib/adminAuth';
import { toast } from 'sonner';

interface AdminAuthContextType {
  isAdminVerified: boolean;
  isChecking: boolean;
  currentUserId: string | null;
  currentUserEmail: string | null;
}

const AdminAuthContext = createContext<AdminAuthContextType | undefined>(undefined);

export function AdminAuthProvider({ children }: { children: ReactNode }) {
  const [isAdminVerified, setIsAdminVerified] = useState(false);
  const [isChecking, setIsChecking] = useState(true);
  const [currentUserId, setCurrentUserId] = useState<string | null>(null);
  const [currentUserEmail, setCurrentUserEmail] = useState<string | null>(null);
  const navigate = useNavigate();

  useEffect(() => {
    verifyAdmin();
  }, []);

  const verifyAdmin = async () => {
    try {
      const { data: { user }, error: userError } = await supabase.auth.getUser();
      
      if (userError || !user) {
        toast.error("Please login to access admin panel");
        navigate("/auth");
        return;
      }

      setCurrentUserId(user.id);
      setCurrentUserEmail(user.email || null);

      const hasAdminAccess = await isAdmin(user.id);
      
      if (!hasAdminAccess) {
        toast.error("Unauthorized access - Admin privileges required");
        navigate("/dashboard");
        return;
      }

      setIsAdminVerified(true);
    } catch (error) {
      console.error("Admin auth check error:", error);
      toast.error("Authentication error");
      navigate("/auth");
    } finally {
      setIsChecking(false);
    }
  };

  return (
    <AdminAuthContext.Provider value={{ isAdminVerified, isChecking, currentUserId, currentUserEmail }}>
      {children}
    </AdminAuthContext.Provider>
  );
}

export function useAdminAuth() {
  const context = useContext(AdminAuthContext);
  if (context === undefined) {
    throw new Error('useAdminAuth must be used within AdminAuthProvider');
  }
  return context;
}
