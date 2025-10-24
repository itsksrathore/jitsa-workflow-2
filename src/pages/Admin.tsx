import { useState, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Users, CreditCard, DollarSign, Video, Bell, Settings, FileText } from "lucide-react";
import { toast } from "sonner";
import { AdminLayout } from "@/layouts/AdminLayout";
import { Badge } from "@/components/ui/badge";
import { adminSupabaseService } from "@/services/admin/admin-supabase.service";

const Admin = () => {
  const navigate = useNavigate();
  const [loading, setLoading] = useState(true);
  const [stats, setStats] = useState({
    totalUsers: 0,
    totalProjects: 0,
    totalRevenue: 0,
    activeSubscriptions: 0
  });

  useEffect(() => {
    loadAdminData();
  }, []);

  const loadAdminData = async () => {
    try {
      const stats = await adminSupabaseService.getDashboardStats();
      setStats(stats);
    } catch (error: any) {
      console.error("Error loading admin data:", error);
      toast.error("Failed to load admin data");
      
      setStats({
        totalUsers: 0,
        totalProjects: 0,
        totalRevenue: 0,
        activeSubscriptions: 0
      });
    } finally {
      setLoading(false);
    }
  };

  if (loading) {
    return (
      <AdminLayout title="Admin Dashboard" description="Manage users, payments, and system settings">
        <div className="flex items-center justify-center py-12">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-primary"></div>
        </div>
      </AdminLayout>
    );
  }

  return (
    <AdminLayout title="Admin Dashboard" description="Manage users, payments, and system settings">
      {/* Stats Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        <Card className="hover:shadow-glow transition-all duration-300 border-primary/20">
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Total Users</CardTitle>
            <div className="w-10 h-10 rounded-xl bg-primary/10 flex items-center justify-center">
              <Users className="w-5 h-5 text-primary" />
            </div>
          </CardHeader>
          <CardContent>
            <div className="text-3xl font-bold bg-gradient-primary bg-clip-text text-transparent">
              {stats.totalUsers}
            </div>
            <p className="text-xs text-muted-foreground mt-1">Registered accounts</p>
          </CardContent>
        </Card>

        <Card className="hover:shadow-glow transition-all duration-300 border-primary/20">
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Total Projects</CardTitle>
            <div className="w-10 h-10 rounded-xl bg-blue-500/10 flex items-center justify-center">
              <Video className="w-5 h-5 text-blue-600" />
            </div>
          </CardHeader>
          <CardContent>
            <div className="text-3xl font-bold text-blue-600">
              {stats.totalProjects}
            </div>
            <p className="text-xs text-muted-foreground mt-1">Active projects</p>
          </CardContent>
        </Card>

        <Card className="hover:shadow-glow transition-all duration-300 border-primary/20">
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Total Revenue</CardTitle>
            <div className="w-10 h-10 rounded-xl bg-green-500/10 flex items-center justify-center">
              <DollarSign className="w-5 h-5 text-green-600" />
            </div>
          </CardHeader>
          <CardContent>
            <div className="text-3xl font-bold text-green-600">
              ₹{stats.totalRevenue.toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}
            </div>
            <p className="text-xs text-muted-foreground mt-1">Total earnings</p>
          </CardContent>
        </Card>

        <Card className="hover:shadow-glow transition-all duration-300 border-primary/20">
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Active Subscriptions</CardTitle>
            <div className="w-10 h-10 rounded-xl bg-purple-500/10 flex items-center justify-center">
              <CreditCard className="w-5 h-5 text-purple-600" />
            </div>
          </CardHeader>
          <CardContent>
            <div className="text-3xl font-bold text-purple-600">
              {stats.activeSubscriptions}
            </div>
            <p className="text-xs text-muted-foreground mt-1">Premium users</p>
          </CardContent>
        </Card>
      </div>

      {/* Quick Access Grid - Database Management */}
      <div className="grid gap-6 mb-6 md:grid-cols-2">
        <Card className="shadow-elegant hover:shadow-glow transition-all">
          <CardHeader>
            <CardTitle className="flex items-center gap-2">
              <div className="w-10 h-10 rounded-xl bg-gradient-primary flex items-center justify-center">
                <Settings className="w-5 h-5 text-white" />
              </div>
              Database Management
            </CardTitle>
            <CardDescription>Manage database, tables, queries, and backups</CardDescription>
          </CardHeader>
          <CardContent className="grid grid-cols-2 gap-3">
            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/database")}
            >
              <Settings className="w-5 h-5" />
              <span className="text-xs">Database Overview</span>
            </Button>
            
            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/tables")}
            >
              <FileText className="w-5 h-5" />
              <span className="text-xs">Tables</span>
            </Button>

            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/query")}
            >
              <FileText className="w-5 h-5" />
              <span className="text-xs">Query Console</span>
            </Button>

            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/backups")}
            >
              <Settings className="w-5 h-5" />
              <span className="text-xs">Backups</span>
            </Button>
          </CardContent>
        </Card>

        <Card className="shadow-elegant hover:shadow-glow transition-all">
          <CardHeader>
            <CardTitle className="flex items-center gap-2">
              <div className="w-10 h-10 rounded-xl bg-gradient-primary flex items-center justify-center">
                <Users className="w-5 h-5 text-white" />
              </div>
              User & Content Management
            </CardTitle>
            <CardDescription>Manage users, projects, and subscriptions</CardDescription>
          </CardHeader>
          <CardContent className="grid grid-cols-2 gap-3">
            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/users")}
            >
              <Users className="w-5 h-5" />
              <span className="text-xs">Users</span>
            </Button>
            
            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/projects")}
            >
              <Video className="w-5 h-5" />
              <span className="text-xs">Projects</span>
            </Button>

            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/subscriptions")}
            >
              <CreditCard className="w-5 h-5" />
              <span className="text-xs">Subscriptions</span>
            </Button>

            <Button 
              className="h-auto py-3 flex-col gap-2"
              variant="outline"
              onClick={() => navigate("/admin/payments")}
            >
              <DollarSign className="w-5 h-5" />
              <span className="text-xs">Payments</span>
            </Button>
          </CardContent>
        </Card>
      </div>

      {/* System Management */}
      <Card className="shadow-elegant">
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <div className="w-10 h-10 rounded-xl bg-gradient-primary flex items-center justify-center">
              <Settings className="w-5 h-5 text-white" />
            </div>
            System Configuration
          </CardTitle>
          <CardDescription>Configure system settings and monitoring</CardDescription>
        </CardHeader>
        <CardContent className="grid grid-cols-2 md:grid-cols-4 gap-3">
          <Button 
            className="h-auto py-3 flex-col gap-2"
            variant="outline"
            onClick={() => navigate("/admin/notifications")}
          >
            <Bell className="w-5 h-5" />
            <span className="text-xs">Notifications</span>
          </Button>

          <Button 
            className="h-auto py-3 flex-col gap-2"
            variant="outline"
            onClick={() => navigate("/admin/performance")}
          >
            <Settings className="w-5 h-5" />
            <span className="text-xs">Performance</span>
          </Button>

          <Button 
            className="h-auto py-3 flex-col gap-2"
            variant="outline"
            onClick={() => navigate("/admin/ai-models")}
          >
            <Settings className="w-5 h-5" />
            <span className="text-xs">AI Models</span>
          </Button>

          <Button 
            className="h-auto py-3 flex-col gap-2"
            variant="outline"
            onClick={() => navigate("/admin/settings")}
          >
            <Settings className="w-5 h-5" />
            <span className="text-xs">Settings</span>
          </Button>
        </CardContent>
      </Card>
    </AdminLayout>
  );
};

export default Admin;
