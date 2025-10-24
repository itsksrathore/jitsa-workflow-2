import { useState } from "react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { RadioGroup, RadioGroupItem } from "@/components/ui/radio-group";
import { Eye, Edit, MessageSquare, Lock, Send } from "lucide-react";
import { toast } from "sonner";
import { apiClient } from "@/lib/api-client";

interface AccessRequestDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  projectId: string;
  projectName: string;
  shareToken: string;
  onRequestSent: () => void;
}

export const AccessRequestDialog = ({
  open,
  onOpenChange,
  projectId,
  projectName,
  shareToken,
  onRequestSent,
}: AccessRequestDialogProps) => {
  const [accessLevel, setAccessLevel] = useState<'view' | 'chat' | 'edit'>('view');
  const [message, setMessage] = useState('');
  const [loading, setLoading] = useState(false);

  const handleSubmit = async () => {
    setLoading(true);
    try {
      const user = await apiClient.getCurrentUser();
      const profile = await apiClient.getProfile(user!.id);

      await apiClient.createAccessRequest({
        project_id: projectId,
        share_token: shareToken,
        requester_user_id: user!.id,
        requester_email: user!.email,
        requester_name: profile?.full_name || user!.email,
        requested_access_level: accessLevel,
        message: message.trim() || undefined,
      });

      toast.success("Access request sent successfully!");
      onRequestSent();
      onOpenChange(false);
      setMessage('');
      setAccessLevel('view');
    } catch (error: any) {
      toast.error(error.message || "Failed to send access request");
    } finally {
      setLoading(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-[500px]">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <Lock className="w-5 h-5" />
            Request Access
          </DialogTitle>
          <DialogDescription>
            Request access to "{projectName}"
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-4 py-4">
          <div className="space-y-3">
            <Label>What level of access do you need?</Label>
            <RadioGroup value={accessLevel} onValueChange={(v) => setAccessLevel(v as any)}>
              <div className="flex items-center space-x-2 p-3 border rounded-lg hover:bg-accent/50 transition-colors">
                <RadioGroupItem value="view" id="view" />
                <Label htmlFor="view" className="flex-1 cursor-pointer">
                  <div className="flex items-center gap-2 font-medium">
                    <Eye className="w-4 h-4" />
                    View Only
                  </div>
                  <p className="text-xs text-muted-foreground mt-1">
                    View project details and versions
                  </p>
                </Label>
              </div>

              <div className="flex items-center space-x-2 p-3 border rounded-lg hover:bg-accent/50 transition-colors">
                <RadioGroupItem value="chat" id="chat" />
                <Label htmlFor="chat" className="flex-1 cursor-pointer">
                  <div className="flex items-center gap-2 font-medium">
                    <MessageSquare className="w-4 h-4" />
                    Chat Access
                  </div>
                  <p className="text-xs text-muted-foreground mt-1">
                    View + participate in project chat
                  </p>
                </Label>
              </div>

              <div className="flex items-center space-x-2 p-3 border rounded-lg hover:bg-accent/50 transition-colors">
                <RadioGroupItem value="edit" id="edit" />
                <Label htmlFor="edit" className="flex-1 cursor-pointer">
                  <div className="flex items-center gap-2 font-medium">
                    <Edit className="w-4 h-4" />
                    Edit Access
                  </div>
                  <p className="text-xs text-muted-foreground mt-1">
                    View + Chat + add feedback and corrections
                  </p>
                </Label>
              </div>
            </RadioGroup>
          </div>

          <div className="space-y-2">
            <Label htmlFor="message">Message to Project Owner (Optional)</Label>
            <Textarea
              id="message"
              placeholder="Explain why you need access to this project..."
              value={message}
              onChange={(e) => setMessage(e.target.value)}
              rows={3}
            />
          </div>
        </div>

        <div className="flex justify-end gap-2">
          <Button
            variant="outline"
            onClick={() => onOpenChange(false)}
            disabled={loading}
          >
            Cancel
          </Button>
          <Button
            onClick={handleSubmit}
            disabled={loading}
            className="gap-2"
          >
            <Send className="w-4 h-4" />
            {loading ? "Sending..." : "Send Request"}
          </Button>
        </div>
      </DialogContent>
    </Dialog>
  );
};
