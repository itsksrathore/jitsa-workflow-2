import { Toaster } from "@/components/ui/toaster";
import { Toaster as Sonner } from "@/components/ui/sonner";
import { TooltipProvider } from "@/components/ui/tooltip";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { BrowserRouter, Routes, Route } from "react-router-dom";
import { AuthProvider } from "@/contexts/AuthContext";
import { ThemeProvider } from "@/contexts/ThemeContext";
import { AdminAuthProvider } from "@/contexts/AdminAuthContext";
import { XrozenAI } from "@/components/ai/XrozenAI";
import { ProtectedRoute } from "@/components/ProtectedRoute";
import { DataPrefetchProvider } from "@/components/DataPrefetchProvider";
import Index from "./pages/Index";
import Auth from "./pages/Auth";
import Dashboard from "./pages/Dashboard";
import Projects from "./pages/Projects";
import ProjectDetails from "./pages/ProjectDetails";
import SharedProject from "./pages/SharedProject";
import VideoPreview from "./pages/VideoPreview";
import Profile from "./pages/Profile";
import Chat from "./pages/Chat";
import Admin from "./pages/Admin";
import Editors from "./pages/Editors";
import Clients from "./pages/Clients";
import Invoices from "./pages/Invoices";
import AdminUsers from "./pages/AdminUsers";
import AdminPlans from "./pages/AdminPlans";
import AdminAPI from "./pages/AdminAPI";
import AdminProjects from "./pages/AdminProjects";
import AdminPayments from "./pages/AdminPayments";
import AdminLogs from "./pages/AdminLogs";
import DebugPage from "./pages/DebugPage";
import Settings from "./pages/Settings";
import EditorWorkSheet from "./pages/EditorWorkSheet";
import ClientWorkSheet from "./pages/ClientWorkSheet";
import XrozenAIPage from "./pages/XrozenAI";
import NotFound from "./pages/NotFound";
import SubscriptionSelect from "./pages/SubscriptionSelect";
import AdminSubscriptions from "./pages/AdminSubscriptions";
import AdminPlansManagement from "./pages/AdminPlansManagement";
import AdminSettings from "./pages/AdminSettings";
import AdminNotifications from "./pages/AdminNotifications";
import AdminTables from "./pages/AdminTables";
import DatabaseOverview from "./pages/admin/DatabaseOverview";
import AdminQuery from "./pages/AdminQuery";
import AdminMigrations from "./pages/AdminMigrations";
import AdminBackups from "./pages/AdminBackups";
import AdminPerformance from "./pages/AdminPerformance";
import AdminAIModels from "./pages/AdminAIModels";
import Calendar from "./pages/Calendar";

import Notifications from "./pages/Notifications";
import BillingHistory from "./pages/BillingHistory";
import SubscriptionManagement from "./pages/SubscriptionManagement";
import About from "./pages/About";
import Contact from "./pages/Contact";
import Pricing from "./pages/Pricing";

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 5 * 60 * 1000, // 5 minutes - data stays fresh
      gcTime: 10 * 60 * 1000, // 10 minutes - cache retention
      refetchOnWindowFocus: false, // Don't refetch on window focus
      refetchOnReconnect: false, // Don't refetch on reconnect
      retry: 1, // Only retry failed requests once
    },
  },
});

console.log('✅ App initialized with Calendar route');

const App = () => (
  <QueryClientProvider client={queryClient}>
    <ThemeProvider>
      <AuthProvider>
        <DataPrefetchProvider>
          <TooltipProvider>
            <Toaster />
            <Sonner />
            <BrowserRouter future={{ v7_startTransition: true, v7_relativeSplatPath: true }}>
          <Routes>
            {/* Public routes */}
            <Route path="/" element={<Index />} />
            <Route path="/auth" element={<Auth />} />
            <Route path="/about" element={<About />} />
            <Route path="/contact" element={<Contact />} />
            <Route path="/pricing" element={<Pricing />} />
            
            {/* Protected routes - require authentication */}
            <Route path="/dashboard" element={<ProtectedRoute><Dashboard /></ProtectedRoute>} />
            <Route path="/projects" element={<ProtectedRoute><Projects /></ProtectedRoute>} />
            <Route path="/projects/:projectId" element={<ProtectedRoute><ProjectDetails /></ProtectedRoute>} />
            <Route path="/shared/:shareToken" element={<SharedProject />} />
            <Route path="/video-preview/:versionId" element={<VideoPreview />} />
            <Route path="/profile" element={<ProtectedRoute><Profile /></ProtectedRoute>} />
            <Route path="/chat" element={<ProtectedRoute><Chat /></ProtectedRoute>} />
            <Route path="/calendar" element={<ProtectedRoute><Calendar /></ProtectedRoute>} />
            <Route path="/notifications" element={<ProtectedRoute><Notifications /></ProtectedRoute>} />
            <Route path="/editors" element={<ProtectedRoute><Editors /></ProtectedRoute>} />
            <Route path="/editors/:editorId/worksheet" element={<ProtectedRoute><EditorWorkSheet /></ProtectedRoute>} />
            <Route path="/clients" element={<ProtectedRoute><Clients /></ProtectedRoute>} />
            <Route path="/clients/:clientId/worksheet" element={<ProtectedRoute><ClientWorkSheet /></ProtectedRoute>} />
            <Route path="/invoices" element={<ProtectedRoute><Invoices /></ProtectedRoute>} />
            <Route path="/settings" element={<ProtectedRoute><Settings /></ProtectedRoute>} />
            <Route path="/billing-history" element={<ProtectedRoute><BillingHistory /></ProtectedRoute>} />
            <Route path="/subscription-select" element={<ProtectedRoute><SubscriptionSelect /></ProtectedRoute>} />
            <Route path="/subscription-management" element={<ProtectedRoute><SubscriptionManagement /></ProtectedRoute>} />
            <Route path="/debug" element={<ProtectedRoute><DebugPage /></ProtectedRoute>} />
            
            {/* Admin routes - require authentication + admin role */}
            <Route path="/admin" element={<ProtectedRoute><AdminAuthProvider><Admin /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/database" element={<ProtectedRoute><AdminAuthProvider><DatabaseOverview /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/tables" element={<ProtectedRoute><AdminAuthProvider><AdminTables /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/query" element={<ProtectedRoute><AdminAuthProvider><AdminQuery /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/migrations" element={<ProtectedRoute><AdminAuthProvider><AdminMigrations /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/backups" element={<ProtectedRoute><AdminAuthProvider><AdminBackups /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/performance" element={<ProtectedRoute><AdminAuthProvider><AdminPerformance /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/ai-models" element={<ProtectedRoute><AdminAuthProvider><AdminAIModels /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/users" element={<ProtectedRoute><AdminAuthProvider><AdminUsers /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/plans" element={<ProtectedRoute><AdminAuthProvider><AdminPlans /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/api" element={<ProtectedRoute><AdminAuthProvider><AdminAPI /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/projects" element={<ProtectedRoute><AdminAuthProvider><AdminProjects /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/payments" element={<ProtectedRoute><AdminAuthProvider><AdminPayments /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/logs" element={<ProtectedRoute><AdminAuthProvider><AdminLogs /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/subscriptions" element={<ProtectedRoute><AdminAuthProvider><AdminSubscriptions /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/plans-management" element={<ProtectedRoute><AdminAuthProvider><AdminPlansManagement /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/settings" element={<ProtectedRoute><AdminAuthProvider><AdminSettings /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/admin/notifications" element={<ProtectedRoute><AdminAuthProvider><AdminNotifications /></AdminAuthProvider></ProtectedRoute>} />
            <Route path="/xrozen-ai" element={<ProtectedRoute><XrozenAIPage /></ProtectedRoute>} />
            {/* ADD ALL CUSTOM ROUTES ABOVE THE CATCH-ALL "*" ROUTE */}
            <Route path="*" element={<NotFound />} />
          </Routes>
          <XrozenAI />
        </BrowserRouter>
          </TooltipProvider>
        </DataPrefetchProvider>
      </AuthProvider>
    </ThemeProvider>
  </QueryClientProvider>
);

export default App;
