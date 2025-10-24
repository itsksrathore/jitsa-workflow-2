import { useState, useEffect } from "react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Card, CardContent } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { ScrollArea } from "@/components/ui/scroll-area";
import { UserCheck, UserX, Clock, Eye, Edit, MessageSquare, Shield } from "lucide-react";
import { toast } from "sonner";
import { apiClient } from "@/lib/api-client";
import { formatDistanceToNow } from "date-fns";

interface AccessRequest {
  id: string;
  project_id: string;
  requester_user_id: string;
  requester_email: string;
  requester_name: string;
  requested_access_level: string;
  status: 'pending' | 'approved' | 'rejected';
  message?: string;
  created_at: string;
  project?: {
    name: string;
  };
}

interface AccessRequestsManagerProps {
  projectId?: string;
  showAll?: boolean;
}

export const AccessRequestsManager = ({ projectId, showAll = false }: AccessRequestsManagerProps) => {
  const [open, setOpen] = useState(false);
  const [requests, setRequests] = useState<AccessRequest[]>([]);
  const [loading, setLoading] = useState(false);
  const [pendingCount, setPendingCount] = useState(0);

  useEffect(() => {
    if (open) {
      loadRequests();
    }
  }, [open, projectId]);

  const loadRequests = async () => {
    setLoading(true);
    try {
      const data = projectId 
        ? await apiClient.getProjectAccessRequests(projectId)
        : await apiClient.getAllAccessRequests();
      
      setRequests((data || []) as AccessRequest[]);
      setPendingCount((data || []).filter((r: AccessRequest) => r.status === 'pending').length);
    } catch (error) {
      console.error("Error loading access requests:", error);
    } finally {
      setLoading(false);
    }
  };

  const handleApprove = async (requestId: string) => {
    try {
      console.log('🔧 AccessRequestsManager: Approving request:', requestId);
      await apiClient.updateAccessRequest(requestId, { 
        status: 'approved',
        reviewed_at: new Date().toISOString()
      });
      toast.success("Access request approved!");
      loadRequests();
    } catch (error: any) {
      console.error('❌ AccessRequestsManager: Error approving request:', error);
      toast.error(error.message || "Failed to approve request");
    }
  };

  const handleReject = async (requestId: string) => {
    try {
      console.log('🔧 AccessRequestsManager: Rejecting request:', requestId);
      await apiClient.updateAccessRequest(requestId, { 
        status: 'rejected',
        reviewed_at: new Date().toISOString()
      });
      toast.success("Access request rejected");
      loadRequests();
    } catch (error: any) {
      console.error('❌ AccessRequestsManager: Error rejecting request:', error);
      toast.error(error.message || "Failed to reject request");
    }
  };

  const getAccessIcon = (level: string) => {
    switch (level) {
      case 'view': return <Eye className="w-3 h-3" />;
      case 'edit': return <Edit className="w-3 h-3" />;
      case 'chat': return <MessageSquare className="w-3 h-3" />;
      default: return <Shield className="w-3 h-3" />;
    }
  };

  const getStatusBadge = (status: string) => {
    switch (status) {
      case 'pending':
        return <Badge variant="outline" className="text-yellow-600"><Clock className="w-3 h-3 mr-1" />Pending</Badge>;
      case 'approved':
        return <Badge variant="outline" className="text-green-600"><UserCheck className="w-3 h-3 mr-1" />Approved</Badge>;
      case 'rejected':
        return <Badge variant="outline" className="text-red-600"><UserX className="w-3 h-3 mr-1" />Rejected</Badge>;
    }
  };

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button variant="outline" size="sm" className="relative">
          <UserCheck className="w-4 h-4 mr-2" />
          Access Requests
          {pendingCount > 0 && (
            <Badge className="ml-2 h-5 min-w-5 rounded-full px-1.5 bg-primary">
              {pendingCount}
            </Badge>
          )}
        </Button>
      </DialogTrigger>
      <DialogContent className="sm:max-w-[700px] max-h-[80vh]">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <UserCheck className="w-5 h-5" />
            Access Requests
            {pendingCount > 0 && (
              <Badge variant="default">{pendingCount} Pending</Badge>
            )}
          </DialogTitle>
          <DialogDescription>
            Review and manage project access requests
          </DialogDescription>
        </DialogHeader>

        <ScrollArea className="max-h-[60vh] pr-4">
          {loading ? (
            <div className="text-center py-12">
              <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary mx-auto"></div>
            </div>
          ) : requests.length === 0 ? (
            <Card>
              <CardContent className="pt-6 pb-6 text-center">
                <UserCheck className="w-12 h-12 mx-auto mb-3 text-muted-foreground opacity-50" />
                <p className="text-muted-foreground">No access requests</p>
              </CardContent>
            </Card>
          ) : (
            <div className="space-y-3">
              {requests.map((request) => (
                <Card key={request.id} className={request.status === 'pending' ? 'border-primary/50' : ''}>
                  <CardContent className="pt-4 pb-4">
                    <div className="space-y-3">
                      <div className="flex items-start justify-between gap-3">
                        <div className="flex-1 min-w-0">
                          <div className="flex items-center gap-2 mb-1">
                            <h4 className="font-semibold truncate">{request.requester_name}</h4>
                            {getStatusBadge(request.status)}
                          </div>
                          <p className="text-sm text-muted-foreground truncate">
                            {request.requester_email}
                          </p>
                          {showAll && request.project && (
                            <p className="text-xs text-muted-foreground mt-1">
                              Project: {request.project.name}
                            </p>
                          )}
                        </div>
                        
                        <Badge variant="outline" className="gap-1 flex-shrink-0">
                          {getAccessIcon(request.requested_access_level)}
                          {request.requested_access_level}
                        </Badge>
                      </div>

                      {request.message && (
                        <div className="bg-muted/50 p-3 rounded-md">
                          <p className="text-sm">{request.message}</p>
                        </div>
                      )}

                      <div className="flex items-center justify-between text-xs text-muted-foreground">
                        <span>
                          {formatDistanceToNow(new Date(request.created_at), { addSuffix: true })}
                        </span>
                        
                        {request.status === 'pending' && (
                          <div className="flex gap-2">
                            <Button
                              size="sm"
                              variant="outline"
                              onClick={() => handleReject(request.id)}
                              className="h-7 text-xs"
                            >
                              <UserX className="w-3 h-3 mr-1" />
                              Reject
                            </Button>
                            <Button
                              size="sm"
                              onClick={() => handleApprove(request.id)}
                              className="h-7 text-xs"
                            >
                              <UserCheck className="w-3 h-3 mr-1" />
                              Approve
                            </Button>
                          </div>
                        )}
                      </div>
                    </div>
                  </CardContent>
                </Card>
              ))}
            </div>
          )}
        </ScrollArea>
      </DialogContent>
    </Dialog>
  );
};
