// @ts-nocheck
import { useState, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Plus, Mail, Building, Users, DollarSign, Calendar, Edit, Trash2 } from "lucide-react";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle, AlertDialogTrigger } from "@/components/ui/alert-dialog";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { toast } from "sonner";
import { SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import { AppSidebar } from "@/components/AppSidebar";
import { supabase } from "@/integrations/supabase/client";
import { useClients as usePrefetchedClients } from "@/hooks/usePrefetchedData";

interface Client {
  id: string;
  name: string;
  email: string;
  company: string;
  employment_type: 'individual' | 'company' | 'agency';
  phone: string | null;
}

export default function Clients() {
  const navigate = useNavigate();
  const [isDialogOpen, setIsDialogOpen] = useState(false);
  const [editingClient, setEditingClient] = useState<Client | null>(null);
  const [formData, setFormData] = useState({
    name: "",
    email: "",
    company: "",
    employment_type: "individual" as 'individual' | 'company' | 'agency',
    phone: "",
  });

  // Use prefetched clients - instant load!
  const { data: clients = [], refetch: refetchClients } = usePrefetchedClients();

  useEffect(() => {
    console.log('✅ Clients: Using prefetched data - instant load!', clients.length, 'clients');
    console.log('🔧 Clients: Raw clients data:', clients);
    console.log('🔧 Clients: Clients array type:', typeof clients);
    console.log('🔧 Clients: Is clients array?', Array.isArray(clients));
    
    // Detailed data structure analysis
    if (clients.length > 0) {
      console.log('🔧 Clients: First client structure:', clients[0]);
      console.log('🔧 Clients: First client keys:', Object.keys(clients[0]));
      console.log('🔧 Clients: First client name:', clients[0].name);
      console.log('🔧 Clients: First client email:', clients[0].email);
    }
  }, [clients]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        navigate("/auth");
        return;
      }

      if (editingClient) {
        // Update existing client
        const { error } = await supabase
          .from('clients' as any)
          .update({
            name: formData.name,
            email: formData.email,
            company: formData.company,
            employment_type: formData.employment_type,
            phone: formData.phone,
          })
          .eq('id', editingClient.id);

        if (error) throw error;
        toast.success("Client updated successfully");
      } else {
        // Check if client already added by this user
        const { data: existingClient } = await supabase
          .from('clients' as any)
          .select('id, user_id, created_by')
          .eq('email', formData.email)
          .eq('created_by', user.id)
          .maybeSingle();
        
        if (existingClient) {
          toast.error("You have already added this client");
          return;
        }
        
        // Check if this email belongs to an existing user (user profile)
        const { data: userProfile } = await supabase
          .from('clients' as any)
          .select('id, user_id, name')
          .eq('email', formData.email)
          .not('user_id', 'is', null)
          .maybeSingle();
        
        if (userProfile) {
          toast.success(`Client "${userProfile.name}" is already registered. You can now collaborate with them.`);
          await refetchClients();
          setIsDialogOpen(false);
          setFormData({ name: "", email: "", company: "", employment_type: "individual", phone: "" });
          return;
        }
        
        // Create new client contact
        const { error } = await supabase
          .from('clients' as any)
          .insert({
            name: formData.name,
            email: formData.email,
            company: formData.company,
            employment_type: formData.employment_type,
            phone: formData.phone,
            created_by: user.id, // Set creator for proper access control
          });

        if (error) {
          if (error.code === '23505') {
            toast.error("A client with this email already exists");
            return;
          }
          throw error;
        }

        toast.success("Client added successfully");
      }
      
      await refetchClients(); // Refetch from cache

      setIsDialogOpen(false);
      setEditingClient(null);
      setFormData({ name: "", email: "", company: "", employment_type: "individual", phone: "" });
    } catch (error) {
      console.error("Error saving client:", error);
      toast.error("Failed to save client");
    }
  };

  const handleEdit = (client: Client) => {
    setEditingClient(client);
    setFormData({
      name: client.name,
      email: client.email,
      company: client.company || "",
      employment_type: client.employment_type,
      phone: client.phone || "",
    });
    setIsDialogOpen(true);
  };

  const handleDelete = async (clientId: string) => {
    try {
      const { error } = await supabase
        .from('clients' as any)
        .delete()
        .eq('id', clientId);
      
      if (error) throw error;
      
      await refetchClients(); // Refetch from cache
      toast.success("Client deleted successfully");
    } catch (error) {
      console.error("Error deleting client:", error);
      toast.error("Failed to delete client");
    }
  };

  const handleDialogClose = (open: boolean) => {
    setIsDialogOpen(open);
    if (!open) {
      setEditingClient(null);
      setFormData({ name: "", email: "", company: "", employment_type: "individual", phone: "" });
    }
  };

  // No loading state needed - data is prefetched!

  return (
    <SidebarProvider>
      <div className="flex w-full min-h-screen">
        <AppSidebar />
        <div className="flex-1 bg-background dark:bg-background">
          <header className="border-b bg-card/50 dark:bg-card/50 backdrop-blur-sm sticky top-0 z-50">
            <div className="flex items-center justify-between px-3 sm:px-4 lg:px-6 py-3 sm:py-4 gap-3 sm:gap-4">
              <div className="flex items-center gap-2 sm:gap-4 flex-1 min-w-0">
                <SidebarTrigger />
                <div className="flex items-center gap-2 sm:gap-3 flex-1 min-w-0">
                  <div className="w-8 h-8 sm:w-10 sm:h-10 rounded-xl bg-primary flex items-center justify-center shadow-glow flex-shrink-0">
                    <Users className="w-4 h-4 sm:w-5 sm:h-5 text-primary-foreground" />
                  </div>
                  <div className="min-w-0 flex-1">
                    <h1 className="text-base sm:text-lg lg:text-xl font-bold truncate">Clients</h1>
                    <p className="text-xs sm:text-sm text-muted-foreground hidden sm:block">Manage your client relationships</p>
                  </div>
                </div>
              </div>

              <Dialog open={isDialogOpen} onOpenChange={handleDialogClose}>
                <DialogTrigger asChild>
                  <Button className="gradient-primary h-8 sm:h-9 text-xs sm:text-sm px-3 sm:px-4 flex-shrink-0">
                    <Plus className="w-3 h-3 sm:w-4 sm:h-4 sm:mr-2" />
                    <span className="hidden sm:inline">Add Client</span>
                  </Button>
                </DialogTrigger>
                <DialogContent className="sm:max-w-[500px] max-h-[90vh] overflow-y-auto">
                  <DialogHeader>
                    <DialogTitle className="text-base sm:text-lg">{editingClient ? "Edit Client" : "Add New Client"}</DialogTitle>
                  </DialogHeader>
                  <form onSubmit={handleSubmit} className="space-y-3 sm:space-y-4">
                    <div className="space-y-2">
                      <Label htmlFor="name" className="text-xs sm:text-sm">Name</Label>
                      <Input
                        id="name"
                        value={formData.name}
                        onChange={(e) =>
                          setFormData({ ...formData, name: e.target.value })
                        }
                        required
                        className="h-9 text-xs sm:text-sm"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label htmlFor="email" className="text-xs sm:text-sm">Email</Label>
                      <Input
                        id="email"
                        type="email"
                        value={formData.email}
                        onChange={(e) =>
                          setFormData({ ...formData, email: e.target.value })
                        }
                        required
                        className="h-9 text-xs sm:text-sm"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label htmlFor="company" className="text-xs sm:text-sm">Company</Label>
                      <Input
                        id="company"
                        value={formData.company}
                        onChange={(e) =>
                          setFormData({ ...formData, company: e.target.value })
                        }
                        placeholder="Optional"
                        className="h-9 text-xs sm:text-sm"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label htmlFor="phone" className="text-xs sm:text-sm">Phone</Label>
                      <Input
                        id="phone"
                        value={formData.phone}
                        onChange={(e) =>
                          setFormData({ ...formData, phone: e.target.value })
                        }
                        placeholder="Optional"
                        className="h-9 text-xs sm:text-sm"
                      />
                    </div>
                    
                    <div className="space-y-2">
                      <Label htmlFor="employment_type" className="text-xs sm:text-sm">Client Type</Label>
                      <Select
                        value={formData.employment_type}
                        onValueChange={(value: 'individual' | 'company' | 'agency') =>
                          setFormData({ ...formData, employment_type: value })
                        }
                      >
                        <SelectTrigger className="h-9 text-xs sm:text-sm">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent>
                          <SelectItem value="individual" className="text-xs sm:text-sm">Individual</SelectItem>
                          <SelectItem value="company" className="text-xs sm:text-sm">Company</SelectItem>
                          <SelectItem value="agency" className="text-xs sm:text-sm">Agency</SelectItem>
                        </SelectContent>
                      </Select>
                    </div>

                    <Button type="submit" className="w-full h-9 sm:h-10 text-xs sm:text-sm gradient-primary">
                      {editingClient ? "Update Client" : "Add Client"}
                    </Button>
                  </form>
                </DialogContent>
              </Dialog>
            </div>
          </header>

          <main className="px-3 sm:px-4 lg:px-6 xl:px-8 py-4 sm:py-6 lg:py-8">
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 sm:gap-6">
              {console.log('🔧 Clients: Rendering clients:', clients.length, 'clients')}
              {console.log('🔧 Clients: Clients data for rendering:', clients)}
              {clients.length === 0 ? (
                <div className="col-span-full text-center py-8">
                  <p className="text-muted-foreground">No clients found. Add your first client to get started.</p>
                </div>
              ) : (
                clients.map((client, index) => {
                  console.log(`🔧 Clients: Rendering client ${index}:`, client);
                  return (
                <Card key={client.id} className="shadow-elegant hover:shadow-glow transition-smooth">
                  <CardHeader className="pb-3">
                    <CardTitle className="flex items-center gap-2 text-sm sm:text-base">
                      <div className="w-8 h-8 sm:w-10 sm:h-10 rounded-full gradient-primary flex items-center justify-center text-primary-foreground font-bold text-sm sm:text-base flex-shrink-0">
                        {client.name.charAt(0)}
                      </div>
                      <span className="truncate">{client.name}</span>
                    </CardTitle>
                  </CardHeader>
                  <CardContent className="space-y-2 sm:space-y-3">
                    <div className="flex items-center gap-2 text-xs sm:text-sm text-muted-foreground">
                      <Mail className="h-3 w-3 sm:h-4 sm:w-4 flex-shrink-0" />
                      <span className="truncate">{client.email}</span>
                    </div>
                    {client.company && (
                      <div className="flex items-center gap-2 text-xs sm:text-sm text-muted-foreground">
                        <Building className="h-3 w-3 sm:h-4 sm:w-4 flex-shrink-0" />
                        <span className="truncate">{client.company}</span>
                      </div>
                    )}
                    <div className="flex items-center gap-2 text-xs sm:text-sm text-muted-foreground">
                      <Calendar className="h-3 w-3 sm:h-4 sm:w-4 flex-shrink-0" />
                      {client.employment_type === 'individual' ? 'Individual' : client.employment_type === 'company' ? 'Company' : 'Agency'}
                    </div>
                    {client.phone && (
                      <div className="flex items-center gap-2 text-xs sm:text-sm text-muted-foreground">
                        <Mail className="h-3 w-3 sm:h-4 sm:w-4 flex-shrink-0" />
                        <span className="truncate">{client.phone}</span>
                      </div>
                    )}
                    
                    <div className="flex flex-col gap-2 pt-2">
                      <Button
                        variant="default"
                        size="sm"
                        onClick={() => navigate(`/clients/${client.id}/worksheet`)}
                        className="w-full h-8 sm:h-9 text-xs sm:text-sm gradient-primary"
                      >
                        View Worksheet
                      </Button>
                      <div className="flex gap-2">
                        <Button
                          variant="outline"
                          size="sm"
                          onClick={() => handleEdit(client)}
                          className="flex-1 h-8 sm:h-9 text-xs sm:text-sm"
                        >
                          <Edit className="h-3 w-3 sm:h-4 sm:w-4 mr-1" />
                          Edit
                        </Button>
                        <AlertDialog>
                          <AlertDialogTrigger asChild>
                            <Button variant="outline" size="sm" className="flex-1 h-8 sm:h-9 text-xs sm:text-sm text-destructive hover:text-destructive">
                              <Trash2 className="h-3 w-3 sm:h-4 sm:w-4 mr-1" />
                              Delete
                            </Button>
                          </AlertDialogTrigger>
                          <AlertDialogContent className="sm:max-w-[425px]">
                            <AlertDialogHeader>
                              <AlertDialogTitle className="text-base sm:text-lg">Delete Client?</AlertDialogTitle>
                              <AlertDialogDescription className="text-xs sm:text-sm">
                                Are you sure you want to delete {client.name}? This action cannot be undone.
                              </AlertDialogDescription>
                            </AlertDialogHeader>
                            <AlertDialogFooter className="flex-col sm:flex-row gap-2">
                              <AlertDialogCancel className="h-9 text-xs sm:text-sm m-0">Cancel</AlertDialogCancel>
                              <AlertDialogAction onClick={() => handleDelete(client.id)} className="h-9 text-xs sm:text-sm bg-destructive text-destructive-foreground hover:bg-destructive/90 m-0">
                                Delete
                              </AlertDialogAction>
                            </AlertDialogFooter>
                          </AlertDialogContent>
                        </AlertDialog>
                      </div>
                    </div>
                  </CardContent>
                </Card>
                  );
                })
              )}
            </div>

            {clients.length === 0 && (
              <div className="text-center py-8 sm:py-12">
                <Users className="w-12 h-12 sm:w-16 sm:h-16 mx-auto mb-3 sm:mb-4 text-muted-foreground" />
                <p className="text-sm sm:text-base text-muted-foreground mb-3 sm:mb-4">No clients added yet</p>
                <Button onClick={() => setIsDialogOpen(true)} className="h-9 sm:h-10 text-xs sm:text-sm gradient-primary">
                  <Plus className="w-3 h-3 sm:w-4 sm:h-4 mr-2" />
                  Add Your First Client
                </Button>
              </div>
            )}
          </main>
        </div>
      </div>
    </SidebarProvider>
  );
}
