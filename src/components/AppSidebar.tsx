// @ts-nocheck
import { useEffect, useState, useMemo } from "react";
import { useNavigate, useLocation } from "react-router-dom";
import {
  LayoutDashboard,
  FolderKanban,
  Users,
  UserCircle,
  MessageSquare,
  FileText,
  User,
  Settings,
  Sparkles,
  Bell,
  Calendar,
} from "lucide-react";
import {
  Sidebar,
  SidebarContent,
  SidebarGroup,
  SidebarGroupContent,
  SidebarGroupLabel,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarHeader,
  SidebarFooter,
} from "@/components/ui/sidebar";
import { Badge } from "@/components/ui/badge";
import { supabase } from "@/integrations/supabase/client";
import { useProfile as usePrefetchedProfile } from "@/hooks/usePrefetchedData";

type UserRole = "editor" | "client" | "agency";

interface NavItem {
  title: string;
  url: string;
  icon: any;
  roles: UserRole[];
}

const navItems: NavItem[] = [
  {
    title: "Dashboard",
    url: "/dashboard",
    icon: LayoutDashboard,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Projects",
    url: "/projects",
    icon: FolderKanban,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Calendar",
    url: "/calendar",
    icon: Calendar,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Editors",
    url: "/editors",
    icon: UserCircle,
    roles: ["client", "agency"],
  },
  {
    title: "Clients",
    url: "/clients",
    icon: Users,
    roles: ["editor", "agency"],
  },
  {
    title: "Chat",
    url: "/chat",
    icon: MessageSquare,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Notifications",
    url: "/notifications",
    icon: Bell,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Invoices",
    url: "/invoices",
    icon: FileText,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "XrozenAI",
    url: "/xrozen-ai",
    icon: Sparkles,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Profile",
    url: "/profile",
    icon: User,
    roles: ["editor", "client", "agency"],
  },
  {
    title: "Settings",
    url: "/settings",
    icon: Settings,
    roles: ["editor", "client", "agency"],
  },
];

export function AppSidebar() {
  const navigate = useNavigate();
  const location = useLocation();
  
  // ✅ Use prefetched profile - instant load!
  const { data: profile } = usePrefetchedProfile();
  const userRole = profile?.user_category as UserRole | null;
  
  const [totalUnread, setTotalUnread] = useState(0);
  const [isSharedOnlyUser, setIsSharedOnlyUser] = useState(false);

  // Check if user is a "shared-only" user (only has access via project sharing)
  useEffect(() => {
    const checkUserType = async () => {
      try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return;

        // If user has a proper user_category (agency/editor/client), they are NOT shared-only
        if (userRole && ['editor', 'client', 'agency'].includes(userRole)) {
          setIsSharedOnlyUser(false);
          return;
        }

        // Check if user owns any projects
        const { data: ownedProjects } = await supabase
          .from('projects')
          .select('id', { count: 'exact', head: true })
          .eq('creator_id', user.id);

        // Check if user has shared project access
        const { data: sharedAccess } = await supabase
          .from('project_access')
          .select('id', { count: 'exact', head: true })
          .eq('user_id', user.id);

        // User is shared-only if they have NO owned projects but DO have shared access
        const hasOwnedProjects = (ownedProjects?.length || 0) > 0;
        const hasSharedAccess = (sharedAccess?.length || 0) > 0;
        
        setIsSharedOnlyUser(!hasOwnedProjects && hasSharedAccess);
      } catch (error) {
        console.error("Error checking user type:", error);
      }
    };

    checkUserType();
  }, [userRole]);

  // Load unread message count with real-time updates
  useEffect(() => {
    const loadUnreadCount = async () => {
      try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return;
        
        // Get unread messages count from Supabase
        const { data: unreadData, error } = await supabase
          .from('messages')
          .select('project_id', { count: 'exact' })
          .neq('sender_id', user.id)
          .or('read_status.is.null,read_status.eq.false');
        
        if (!error && unreadData) {
          setTotalUnread(unreadData.length);
          console.log('🔔 AppSidebar: Updated unread count:', unreadData.length);
        }
      } catch (error) {
        console.error("Error loading unread count:", error);
      }
    };

    loadUnreadCount();

    // Listen for WebSocket chat updates for instant notifications
    const handleChatUpdate = (data: any) => {
      console.log('🔔 AppSidebar: Chat update received:', data.event);
      if (data.event === 'message:new') {
        // Instant update when new message arrives
        console.log('🔔 AppSidebar: New message, refreshing count');
        loadUnreadCount();
      }
    };

    // Listen for custom chat:read event (when user reads messages)
    const handleChatRead = () => {
      console.log('🔔 AppSidebar: Chat read event, refreshing count');
      loadUnreadCount();
    };

    // Import websocketClient dynamically to avoid circular deps
    import('@/lib/websocket-client').then(({ websocketClient }) => {
      websocketClient.on('chat:update', handleChatUpdate);
    });

    // Listen to custom events
    window.addEventListener('chat:read', handleChatRead);

    // Also refresh periodically as fallback (reduced to 10 seconds)
    const interval = setInterval(loadUnreadCount, 10000);
    
    return () => {
      clearInterval(interval);
      window.removeEventListener('chat:read', handleChatRead);
      import('@/lib/websocket-client').then(({ websocketClient }) => {
        websocketClient.off('chat:update', handleChatUpdate);
      });
    };
  }, []);

  // Memoize filtered items for better performance
  const filteredNavItems = useMemo(() => {
    return navItems.filter((item) => {
      // Role-based filtering for normal users
      if (userRole && !item.roles.includes(userRole)) {
        return false;
      }

      // 🔒 SHARED-ONLY USER RESTRICTIONS
      // Only hide items for users who ONLY have shared project access
      if (isSharedOnlyUser) {
        // Shared-only users can ONLY access:
        // - Projects (to see shared projects)
        // - Chat (to communicate about shared projects)
        // - Notifications (to get updates)
        // - Profile (to manage their account)
        const allowedForSharedUsers = ["Projects", "Chat", "Notifications", "Profile"];
        
        if (!allowedForSharedUsers.includes(item.title)) {
          return false;
        }
      }

      return true;
    });
  }, [userRole, isSharedOnlyUser]);

  const isActive = (path: string) => location.pathname === path;

  return (
    <Sidebar className="border-r bg-sidebar dark:bg-sidebar">
      <SidebarHeader className="border-b px-3 sm:px-4 lg:px-6 py-3 sm:py-4 bg-sidebar dark:bg-sidebar">
        <h2 className="text-base sm:text-lg lg:text-xl font-bold gradient-text">Xrozen Workflow</h2>
      </SidebarHeader>

      <SidebarContent className="px-2 sm:px-3 bg-sidebar dark:bg-sidebar">
        <SidebarGroup>
          <SidebarGroupLabel className="px-2 sm:px-3 text-xs">Navigation</SidebarGroupLabel>
          <SidebarGroupContent>
            <SidebarMenu className="gap-1">
              {filteredNavItems.map((item) => (
                <SidebarMenuItem key={item.title}>
                  <SidebarMenuButton
                    onClick={() => navigate(item.url)}
                    isActive={isActive(item.url)}
                    tooltip={item.title}
                    className="h-9 sm:h-10 px-2 sm:px-3 text-xs sm:text-sm"
                  >
                    <item.icon className="h-4 w-4 sm:h-[18px] sm:w-[18px] flex-shrink-0" />
                    <span className="truncate">{item.title}</span>
                    {item.title === "Chat" && totalUnread > 0 && (
                      <Badge 
                        variant="default" 
                        className="ml-auto h-5 min-w-5 rounded-full px-1.5 text-xs bg-[#25D366] hover:bg-[#25D366] text-white animate-in fade-in zoom-in duration-200 flex-shrink-0"
                      >
                        {totalUnread > 99 ? '99+' : totalUnread}
                      </Badge>
                    )}
                  </SidebarMenuButton>
                </SidebarMenuItem>
              ))}
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>
      </SidebarContent>

      <SidebarFooter className="border-t p-3 sm:p-4 bg-sidebar dark:bg-sidebar">
        <p className="text-xs text-muted-foreground text-center">
          © 2025 Xrozen
        </p>
      </SidebarFooter>
    </Sidebar>
  );
}
