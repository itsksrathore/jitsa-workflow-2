// @ts-nocheck
/**
 * Admin AI Models Management Page
 * Manage custom AI API keys for XrozenAI
 */

import { useState, useEffect } from "react";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { AdminLayout } from "@/layouts/AdminLayout";
import { Brain, Key, Plus, Trash2, Eye, EyeOff } from "lucide-react";
import { toast } from "sonner";
import { supabase } from "@/integrations/supabase/client";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";

interface ApiKey {
  id: string;
  provider: string;
  api_key: string;
  is_active: boolean;
  created_at: string;
}

export default function AdminAIModels() {
  const [loading, setLoading] = useState(true);
  const [apiKeys, setApiKeys] = useState<ApiKey[]>([]);
  const [showAddDialog, setShowAddDialog] = useState(false);
  const [newProvider, setNewProvider] = useState<string>("");
  const [newApiKey, setNewApiKey] = useState("");
  const [showKeys, setShowKeys] = useState<{[key: string]: boolean}>({});
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    loadApiKeys();
  }, []);

  const loadApiKeys = async () => {
    try {
      const { data, error } = await supabase
        .from('api_keys')
        .select('*')
        .order('created_at', { ascending: false });

      if (error) throw error;
      setApiKeys(data || []);
    } catch (error) {
      console.error("Error loading API keys:", error);
      toast.error("Failed to load API keys");
    } finally {
      setLoading(false);
    }
  };

  const handleAddApiKey = async () => {
    if (!newProvider || !newApiKey.trim()) {
      toast.error("Please select provider and enter API key");
      return;
    }

    setSubmitting(true);
    try {
      const { error } = await supabase
        .from('api_keys')
        .insert({
          provider: newProvider,
          api_key: newApiKey.trim(),
          is_active: true
        });

      if (error) throw error;

      toast.success(`${newProvider} API key added successfully`);
      setShowAddDialog(false);
      setNewProvider("");
      setNewApiKey("");
      loadApiKeys();
    } catch (error: any) {
      console.error("Error adding API key:", error);
      toast.error(error.message || "Failed to add API key");
    } finally {
      setSubmitting(false);
    }
  };

  const handleDeleteApiKey = async (id: string) => {
    if (!confirm("Are you sure you want to delete this API key?")) return;

    try {
      const { error } = await supabase
        .from('api_keys')
        .delete()
        .eq('id', id);

      if (error) throw error;

      toast.success("API key deleted successfully");
      loadApiKeys();
    } catch (error: any) {
      console.error("Error deleting API key:", error);
      toast.error(error.message || "Failed to delete API key");
    }
  };

  const toggleKeyVisibility = (id: string) => {
    setShowKeys(prev => ({ ...prev, [id]: !prev[id] }));
  };

  const maskApiKey = (key: string) => {
    if (key.length <= 8) return '••••••••';
    return key.slice(0, 4) + '••••••••' + key.slice(-4);
  };

  if (loading) {
    return (
      <AdminLayout title="AI API Keys" description="Manage your AI provider API keys">
        <div className="flex items-center justify-center py-12">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-primary"></div>
        </div>
      </AdminLayout>
    );
  }

  return (
    <AdminLayout title="AI API Keys" description="Manage API keys for XrozenAI">
      <div className="max-w-7xl space-y-6">
        {/* Header Card */}
        <Card className="shadow-elegant border-primary/20">
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <Brain className="h-6 w-6 text-primary" />
                <div>
                  <CardTitle>XrozenAI Configuration</CardTitle>
                  <CardDescription>
                    Add and manage your own AI provider API keys
                  </CardDescription>
                </div>
              </div>
              <Button onClick={() => setShowAddDialog(true)}>
                <Plus className="h-4 w-4 mr-2" />
                Add API Key
              </Button>
            </div>
          </CardHeader>
        </Card>

        {/* API Keys List */}
        <Card className="shadow-elegant">
          <CardHeader>
            <CardTitle>Configured API Keys</CardTitle>
            <CardDescription>
              {apiKeys.length === 0 
                ? "No API keys configured. Add one to enable XrozenAI."
                : `${apiKeys.length} API key(s) configured`}
            </CardDescription>
          </CardHeader>
          <CardContent>
            {apiKeys.length === 0 ? (
              <div className="text-center py-12 text-muted-foreground">
                <Key className="h-12 w-12 mx-auto mb-4 opacity-50" />
                <p>No API keys found</p>
                <p className="text-sm mt-2">Add your first API key to get started with XrozenAI</p>
              </div>
            ) : (
              <div className="space-y-4">
                {apiKeys.map((key) => (
                  <div key={key.id} className="flex items-center justify-between p-4 border rounded-lg">
                    <div className="flex items-center gap-4 flex-1">
                      <div className="flex flex-col gap-2">
                        <div className="flex items-center gap-2">
                          <Badge variant={key.is_active ? "default" : "secondary"}>
                            {key.provider.toUpperCase()}
                          </Badge>
                          {key.is_active && (
                            <Badge variant="outline" className="bg-success/10 text-success border-success/20">
                              Active
                            </Badge>
                          )}
                        </div>
                        <div className="flex items-center gap-2">
                          <code className="text-sm bg-muted px-2 py-1 rounded">
                            {showKeys[key.id] ? key.api_key : maskApiKey(key.api_key)}
                          </code>
                          <Button
                            variant="ghost"
                            size="icon"
                            className="h-6 w-6"
                            onClick={() => toggleKeyVisibility(key.id)}
                          >
                            {showKeys[key.id] ? (
                              <EyeOff className="h-3 w-3" />
                            ) : (
                              <Eye className="h-3 w-3" />
                            )}
                          </Button>
                        </div>
                      </div>
                    </div>
                    <Button
                      variant="ghost"
                      size="icon"
                      className="text-destructive hover:text-destructive hover:bg-destructive/10"
                      onClick={() => handleDeleteApiKey(key.id)}
                    >
                      <Trash2 className="h-4 w-4" />
                    </Button>
                  </div>
                ))}
              </div>
            )}
          </CardContent>
        </Card>

        {/* Supported Providers */}
        <Card className="shadow-elegant">
          <CardHeader>
            <CardTitle>Supported AI Providers</CardTitle>
            <CardDescription>XrozenAI supports these AI providers</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="grid gap-4 md:grid-cols-2">
              <div className="p-4 border rounded-lg">
                <h3 className="font-semibold mb-2 flex items-center gap-2">
                  <Brain className="h-4 w-4 text-primary" />
                  Google Gemini
                </h3>
                <p className="text-sm text-muted-foreground mb-2">
                  Fast and powerful models from Google
                </p>
                <ul className="text-xs space-y-1 text-muted-foreground">
                  <li>• gemini-2.0-flash-exp (Default)</li>
                  <li>• gemini-1.5-pro</li>
                  <li>• gemini-1.5-flash</li>
                </ul>
              </div>
              
              <div className="p-4 border rounded-lg">
                <h3 className="font-semibold mb-2 flex items-center gap-2">
                  <Brain className="h-4 w-4 text-primary" />
                  OpenAI
                </h3>
                <p className="text-sm text-muted-foreground mb-2">
                  Industry-leading GPT models
                </p>
                <ul className="text-xs space-y-1 text-muted-foreground">
                  <li>• gpt-4o (Advanced)</li>
                  <li>• gpt-4o-mini (Fast)</li>
                  <li>• gpt-3.5-turbo (Budget)</li>
                </ul>
              </div>

              <div className="p-4 border rounded-lg">
                <h3 className="font-semibold mb-2 flex items-center gap-2">
                  <Brain className="h-4 w-4 text-primary" />
                  Grok (xAI)
                </h3>
                <p className="text-sm text-muted-foreground mb-2">
                  Advanced reasoning from xAI
                </p>
                <ul className="text-xs space-y-1 text-muted-foreground">
                  <li>• grok-beta</li>
                  <li>• Real-time data access</li>
                </ul>
              </div>

              <div className="p-4 border rounded-lg">
                <h3 className="font-semibold mb-2 flex items-center gap-2">
                  <Brain className="h-4 w-4 text-primary" />
                  OpenRouter
                </h3>
                <p className="text-sm text-muted-foreground mb-2">
                  Access to multiple AI models
                </p>
                <ul className="text-xs space-y-1 text-muted-foreground">
                  <li>• Many free models available</li>
                  <li>• Unified API interface</li>
                </ul>
              </div>
            </div>
          </CardContent>
        </Card>
      </div>

      {/* Add API Key Dialog */}
      <Dialog open={showAddDialog} onOpenChange={setShowAddDialog}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Add AI API Key</DialogTitle>
            <DialogDescription>
              Enter your API key from one of the supported providers
            </DialogDescription>
          </DialogHeader>
          
          <div className="space-y-4 py-4">
            <div className="space-y-2">
              <Label>Provider</Label>
              <Select value={newProvider} onValueChange={setNewProvider}>
                <SelectTrigger>
                  <SelectValue placeholder="Select AI provider" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="gemini">Google Gemini</SelectItem>
                  <SelectItem value="openai">OpenAI</SelectItem>
                  <SelectItem value="grok">Grok (xAI)</SelectItem>
                  <SelectItem value="openrouter">OpenRouter</SelectItem>
                </SelectContent>
              </Select>
            </div>

            <div className="space-y-2">
              <Label>API Key</Label>
              <Input
                type="password"
                placeholder="Enter your API key"
                value={newApiKey}
                onChange={(e) => setNewApiKey(e.target.value)}
              />
            </div>
          </div>

          <DialogFooter>
            <Button variant="outline" onClick={() => setShowAddDialog(false)}>
              Cancel
            </Button>
            <Button onClick={handleAddApiKey} disabled={submitting}>
              {submitting ? "Adding..." : "Add API Key"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </AdminLayout>
  );
}
