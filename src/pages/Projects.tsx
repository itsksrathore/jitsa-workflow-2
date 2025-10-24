// @ts-nocheck
import { useEffect, useState, useMemo } from "react";
import { useNavigate } from "react-router-dom";
import { Button } from "@/components/ui/button";
import { Video, Plus } from "lucide-react";
import { toast } from "sonner";
import { supabase } from "@/integrations/supabase/client";
import { SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import { AppSidebar } from "@/components/AppSidebar";
import { ProjectsTable } from "@/components/projects/ProjectsTable";
import { ProjectFormDialog } from "@/components/projects/ProjectFormDialog";
import { ProjectSearch } from "@/components/projects/ProjectSearch";
import { useProjects as usePrefetchedProjects, useEditors as usePrefetchedEditors, useClients as usePrefetchedClients } from "@/hooks/usePrefetchedData";

const Projects = () => {
  const navigate = useNavigate();
  
  // ✅ Use prefetched data - instant load!
  const { data: rawProjects = [], refetch: refetchProjects, isLoading } = usePrefetchedProjects();
  const { data: editors = [] } = usePrefetchedEditors();
  const { data: clients = [] } = usePrefetchedClients();
  
  // Transform projects to match component expectations (title -> name)
  const projects = rawProjects.map((project: any) => ({
    ...project,
    name: project.title || project.name || 'Untitled Project'
  }));
  
  useEffect(() => {
    console.log('✅ Projects Page: Projects loaded:', projects?.length);
    console.log('✅ Projects Page: Loading:', isLoading);
    console.log('✅ Projects Page: Projects:', projects);
  }, [projects, isLoading]);
  
  const [sharedProjects, setSharedProjects] = useState<any[]>([]);
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editingProject, setEditingProject] = useState<any>(null);
  const [searchQuery, setSearchQuery] = useState("");
  const [sortConfig, setSortConfig] = useState<{ key: string; direction: 'asc' | 'desc' } | null>(null);
  const [parentProjectId, setParentProjectId] = useState<string | null>(null);

  useEffect(() => {
    loadSharedProjects();
  }, []);

  // Re-fetch shared projects when component becomes visible
  useEffect(() => {
    const handleVisibilityChange = async () => {
      if (document.visibilityState === 'visible') {
        const { data: { user } } = await supabase.auth.getUser();
        if (user) {
          console.log('🔄 Page visible again, refreshing shared projects');
          loadSharedProjects();
        }
      }
    };

    document.addEventListener('visibilitychange', handleVisibilityChange);
    
    // Also refresh when window gains focus
    const handleFocus = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (user) {
        console.log('🔄 Window focused, refreshing shared projects');
        loadSharedProjects();
      }
    };
    
    window.addEventListener('focus', handleFocus);

    return () => {
      document.removeEventListener('visibilitychange', handleVisibilityChange);
      window.removeEventListener('focus', handleFocus);
    };
  }, []);

  // Projects already loaded via prefetch - no need for loadProjects function

  const loadSharedProjects = async () => {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      // Get shared projects from project_shares table  
      const supabaseAny = supabase as any;
      const { data: sharedData, error } = await supabaseAny
        .from('project_shares')
        .select('project_id, access_level, projects(*)')
        .eq('shared_with_user_id', user.id);
      
      let sharedProjectsData: any[] = [];

      if (error) {
        // If PostgREST can't find relationship, fallback to two-step fetch
        if ((error as any).code === 'PGRST200') {
          console.warn('⚠️ Falling back to two-step fetch for shared projects due to missing FK relationship');

          const { data: sharesOnly, error: sharesErr } = await supabaseAny
            .from('project_shares')
            .select('project_id, access_level')
            .eq('shared_with_user_id', user.id);

          if (sharesErr) throw sharesErr;

          const ids = Array.from(new Set((sharesOnly || []).map((s: any) => s.project_id))).filter(Boolean);

          if (ids.length) {
            const { data: projectsRes, error: projErr } = await supabase
              .from('projects')
              .select('*')
              .in('id', ids);

            if (projErr) throw projErr;

            sharedProjectsData = (sharesOnly || []).map((share: any) => {
              const proj = (projectsRes || []).find((p: any) => p.id === share.project_id);
              return proj ? {
                ...proj,
                share_info: { access_level: share.access_level }
              } : null;
            }).filter(Boolean) as any[];
          }
        } else {
          throw error;
        }
      } else {
        sharedProjectsData = sharedData?.map((share: any) => ({
          ...share.projects,
          share_info: {
            access_level: share.access_level,
          }
        })) || [];
      }
      
      setSharedProjects(sharedProjectsData);
      console.log('🔧 Projects: Shared projects loaded successfully:', sharedProjectsData?.length);
    } catch (error: any) {
      console.error('🔧 Projects: Error loading shared projects:', error);
    }
  };

  // Editors and Clients already loaded via prefetch - no need for load functions

  const handleCreateProject = async (formData: any) => {
    try {
      console.log('🔧 Projects: Creating project with data:', formData);
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        navigate("/auth");
        return;
      }

      if (editingProject) {
        console.log('🔧 Projects: Updating project:', editingProject.id);
        
        // Remove subProjects from formData before updating
        const { subProjects: _, ...cleanFormData } = formData as any;
        
        const updateData = {
          ...cleanFormData,
          title: cleanFormData.title || cleanFormData.name || 'Untitled Project',
          // Convert empty strings to null for numeric fields
          fee: cleanFormData.fee && cleanFormData.fee !== '' ? parseFloat(cleanFormData.fee) : null,
          client_fee: cleanFormData.client_fee && cleanFormData.client_fee !== '' ? parseFloat(cleanFormData.client_fee) : null,
          editor_fee: cleanFormData.editor_fee && cleanFormData.editor_fee !== '' ? parseFloat(cleanFormData.editor_fee) : null,
          agency_margin: cleanFormData.agency_margin && cleanFormData.agency_margin !== '' ? parseFloat(cleanFormData.agency_margin) : null,
          // Convert empty strings to null for other fields
          project_type: cleanFormData.project_type || null,
          description: cleanFormData.description || null,
          raw_footage_link: cleanFormData.raw_footage_link || null,
          assigned_date: cleanFormData.assigned_date || null,
          deadline: cleanFormData.deadline || null,
          editor_id: cleanFormData.editor_id || null,
          client_id: cleanFormData.client_id || null,
          parent_project_id: cleanFormData.parent_project_id || null
        };
        
        const { error } = await supabase
          .from('projects')
          .update(updateData)
          .eq('id', editingProject.id);
          
        if (error) throw error;
        toast.success("Project updated successfully!");
      } else {
        // Build payload only with columns that exist in cloud DB
        const supabaseProjectPayload = {
          title: formData.title || formData.name || 'Untitled Project',
          description: formData.description || null,
          editor_id: formData.editor_id || null,
          deadline: formData.deadline || null,
          assigned_date: formData.assigned_date || null,
          status: formData.status || null,
          creator_id: user.id,
          created_by: user.id,
        };
        console.log('🔧 Projects: Project data to insert:', supabaseProjectPayload);

        // Extract sub-projects if present
        const subProjects = formData.subProjects || [];

        // Create main project
        let createdProject: any = null;
        try {
          const { data, error: insertError } = await supabase
            .from('projects')
            .insert(supabaseProjectPayload)
            .select();

          if (insertError) throw insertError;
          createdProject = data;
        } catch (insertError: any) {
          // Fallback for ON CONFLICT or schema errors
          console.warn('🔧 Projects: Retrying with minimal payload due to insert error', insertError);
          const minimalPayload = {
            title: supabaseProjectPayload.title,
            creator_id: user.id,
            created_by: user.id,
          };

          const { data: minimalData, error: minimalError } = await supabase
            .from('projects')
            .insert(minimalPayload)
            .select();

          if (minimalError) throw minimalError;
          createdProject = minimalData;
        }
        
        // Get the first created project
        const project = Array.isArray(createdProject) && createdProject.length > 0 ? createdProject[0] : null;
        
        if (!project) {
          throw new Error('Failed to create project');
        }
        
        console.log('🔧 Projects: Project created successfully:', project);

        // Link selected client (junction table)
        if (formData.client_id && project?.id) {
          const { error: clientLinkErr } = await supabase
            .from('project_clients')
            .insert({ project_id: project.id, client_id: formData.client_id });
          if (clientLinkErr) {
            console.warn('🔧 Projects: Failed to link client to project:', clientLinkErr);
          }
        }
        
        // Create sub-projects if any
        if (subProjects.length > 0 && project?.id) {
          for (const subProject of subProjects) {
            if (subProject.name) {
              const subPayload: any = {
                title: subProject.title || subProject.name || 'Untitled Sub-Project',
                description: subProject.description || null,
                creator_id: user.id,
                created_by: user.id,
                editor_id: subProject.editor_id || null,
                assigned_date: subProject.assigned_date || null,
                deadline: subProject.deadline || null,
                status: 'draft',
              };
              
              console.log('🔧 Projects: Creating sub-project with data:', subPayload);
              
              const { data: createdSub, error: subError } = await supabase
                .from('projects')
                .insert(subPayload)
                .select()
                .single();
                
              if (subError) {
                console.error('🔧 Projects: Error creating sub-project:', subError);
                throw subError;
              }

              if (subProject.client_id && createdSub?.id) {
                const { error: linkErr } = await supabase
                  .from('project_clients')
                  .insert({ project_id: createdSub.id, client_id: subProject.client_id });
                if (linkErr) {
                  console.warn('🔧 Projects: Failed to link client to sub-project:', linkErr);
                }
              }
                
              if (subError) {
                console.error('🔧 Projects: Error creating sub-project:', subError);
                throw subError;
              }
            }
          }
          toast.success(`Project and ${subProjects.length} sub-project(s) created successfully!`);
        } else {
          toast.success("Project created successfully!");
        }
      }

      setDialogOpen(false);
      setEditingProject(null);
      setParentProjectId(null);
      refetchProjects();
    } catch (error: any) {
      console.error("Project save error:", error);
      toast.error("Failed to save project");
    }
  };

  const handleEdit = (project: any) => {
    setEditingProject(project);
    setParentProjectId(null);
    setDialogOpen(true);
  };

  const handleAddSubProject = (parentId: string) => {
    setParentProjectId(parentId);
    setEditingProject(null);
    setDialogOpen(true);
  };

  const handleDelete = async (projectId: string) => {
    try {
      const { error } = await supabase
        .from('projects')
        .delete()
        .eq('id', projectId);
        
      if (error) {
        // Check if it's a foreign key constraint error
        if (error.code === '23503') {
          toast.error("Cannot delete project: it has related invoices or items. Please delete them first.");
          return;
        }
        throw error;
      }
      
      toast.success("Project deleted successfully");
      refetchProjects();
    } catch (error: any) {
      console.error("Error deleting project:", error);
      toast.error(error.message || "Failed to delete project");
    }
  };

  const handleDialogClose = (open: boolean) => {
    setDialogOpen(open);
    if (!open) {
      setEditingProject(null);
      setParentProjectId(null);
    }
  };

  const handleSort = (key: string) => {
    let direction: 'asc' | 'desc' = 'asc';
    if (sortConfig && sortConfig.key === key && sortConfig.direction === 'asc') {
      direction = 'desc';
    }
    setSortConfig({ key, direction });
  };

  const filteredAndSortedProjects = useMemo(() => {
    // Filter out sub-projects from main projects list
    const mainProjects = (projects || []).filter((p: any) => !p.is_subproject);
    
    // Combine owned and shared projects
    let allProjects = [
      ...mainProjects.map(p => ({ ...p, is_shared: false })),
      ...sharedProjects.map(p => ({ ...p, is_shared: true }))
    ];

    // Remove duplicates (if user is both owner and has shared access)
    const uniqueProjects = allProjects.reduce((acc, project) => {
      const existing = acc.find(p => p.id === project.id);
      if (!existing) {
        acc.push(project);
      } else if (project.is_shared && !existing.is_shared) {
        // Keep the owned version, just mark it as also shared
        existing.also_shared = true;
      }
      return acc;
    }, [] as any[]);

    let filtered = uniqueProjects;

    // Filter by search query
    if (searchQuery) {
      const query = searchQuery.toLowerCase();
      filtered = filtered.filter(project =>
        project.name.toLowerCase().includes(query) ||
        project.project_type?.toLowerCase().includes(query) ||
        project.status.toLowerCase().includes(query) ||
        project.description?.toLowerCase().includes(query)
      );
    }

    // Sort
    if (sortConfig) {
      filtered = [...filtered].sort((a, b) => {
        const aValue = a[sortConfig.key] || '';
        const bValue = b[sortConfig.key] || '';
        
        if (aValue < bValue) return sortConfig.direction === 'asc' ? -1 : 1;
        if (aValue > bValue) return sortConfig.direction === 'asc' ? 1 : -1;
        return 0;
      });
    }

    return filtered;
  }, [projects, sharedProjects, searchQuery, sortConfig]);

  const handleProjectClick = (projectId: string, project?: any) => {
    // If project is shared, navigate to shared link instead
    if (project?.is_shared && project?.share_info?.share_token) {
      navigate(`/shared/${project.share_info.share_token}`);
    } else {
      navigate(`/projects/${projectId}`);
    }
  };

  // No loading state needed - data is prefetched!

  return (
    <SidebarProvider>
      <div className="flex w-full min-h-screen">
        <AppSidebar />
        <div className="flex-1 bg-background dark:bg-background">
          <header className="border-b bg-card/50 dark:bg-card/50 backdrop-blur-sm sticky top-0 z-50">
            <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between px-3 sm:px-4 lg:px-6 py-3 sm:py-4 gap-3 sm:gap-4">
              <div className="flex items-center gap-2 sm:gap-4 w-full sm:w-auto">
                <SidebarTrigger />
                <div className="flex items-center gap-2 sm:gap-3 flex-1 min-w-0">
                  <div className="w-8 h-8 sm:w-10 sm:h-10 rounded-xl bg-primary flex items-center justify-center shadow-glow flex-shrink-0">
                    <Video className="w-4 h-4 sm:w-5 sm:h-5 text-primary-foreground" />
                  </div>
                  <h1 className="text-base sm:text-lg lg:text-xl font-bold truncate">Projects</h1>
                </div>
              </div>
              
              <div className="flex items-center gap-2 sm:gap-4 w-full sm:w-auto">
                <div className="flex-1 sm:flex-initial">
                  <ProjectSearch onSearch={setSearchQuery} />
                </div>
                <Button 
                  variant="outline"
                  className="flex-shrink-0 h-9 sm:h-10 text-xs sm:text-sm px-3 sm:px-4" 
                  onClick={() => setDialogOpen(true)}
                >
                  <Plus className="w-3 h-3 sm:w-4 sm:h-4 sm:mr-2" />
                  <span className="hidden sm:inline">New Project</span>
                  <span className="sm:hidden">New</span>
                </Button>
              </div>
            </div>
          </header>

          <main className="px-4 sm:px-6 lg:px-8 py-4 sm:py-6 lg:py-8">
            <div className="mb-4 sm:mb-6 lg:mb-8">
              <h2 className="text-lg sm:text-xl lg:text-2xl font-bold mb-1 sm:mb-2">Your Projects</h2>
              <p className="text-xs sm:text-sm text-muted-foreground">
                Manage your video editing projects and track progress. Search, sort, and organize with sub-projects.
              </p>
            </div>

            <ProjectsTable
              projects={filteredAndSortedProjects}
              onEdit={handleEdit}
              onDelete={handleDelete}
              onAddSubProject={handleAddSubProject}
              onProjectClick={handleProjectClick}
              sortConfig={sortConfig}
              onSort={handleSort}
            />

            <ProjectFormDialog
              open={dialogOpen}
              onOpenChange={handleDialogClose}
              editingProject={editingProject}
              onSubmit={handleCreateProject}
              editors={editors}
              clients={clients}
              parentProjectId={parentProjectId}
            />
          </main>
        </div>
      </div>
    </SidebarProvider>
  );
};

export default Projects;
