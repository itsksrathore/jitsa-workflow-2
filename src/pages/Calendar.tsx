import { useState } from "react";
import { useNavigate } from "react-router-dom";
import { format, startOfMonth, endOfMonth, eachDayOfInterval, isSameMonth, isSameDay, isToday, parseISO } from "date-fns";
import { ChevronLeft, ChevronRight, Calendar as CalendarIcon, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { ScrollArea } from "@/components/ui/scroll-area";
import { SidebarProvider, SidebarInset, SidebarTrigger } from "@/components/ui/sidebar";
import { AppSidebar } from "@/components/AppSidebar";
import { useCalendarEvents } from "@/hooks/usePrefetchedData";
import { Separator } from "@/components/ui/separator";

interface CalendarEvent {
  id: string;
  title: string;
  created_at: string;
  deadline: string | null;
  status: string;
  description?: string;
  type: 'created' | 'deadline';
}

export default function Calendar() {
  const navigate = useNavigate();
  const [currentDate, setCurrentDate] = useState(new Date());
  const [selectedDate, setSelectedDate] = useState<Date | null>(null);
  
  // ✅ Instant load from prefetched data
  const { data: projects = [], isLoading } = useCalendarEvents();

  // Generate all calendar events from projects
  const calendarEvents: CalendarEvent[] = projects.flatMap((project: any) => {
    const events: CalendarEvent[] = [];
    
    // Add project creation date
    if (project.created_at) {
      events.push({
        id: `${project.id}-created`,
        title: project.title,
        created_at: project.created_at,
        deadline: project.deadline,
        status: project.status,
        description: project.description,
        type: 'created'
      });
    }
    
    // Add deadline if exists
    if (project.deadline) {
      events.push({
        id: `${project.id}-deadline`,
        title: project.title,
        created_at: project.created_at,
        deadline: project.deadline,
        status: project.status,
        description: project.description,
        type: 'deadline'
      });
    }
    
    return events;
  });

  // Get events for a specific date
  const getEventsForDate = (date: Date) => {
    return calendarEvents.filter(event => {
      const eventDate = event.type === 'deadline' 
        ? event.deadline 
        : event.created_at;
      
      if (!eventDate) return false;
      
      try {
        return isSameDay(parseISO(eventDate), date);
      } catch {
        return false;
      }
    });
  };

  // Calendar navigation
  const goToPreviousMonth = () => {
    setCurrentDate(new Date(currentDate.getFullYear(), currentDate.getMonth() - 1));
  };

  const goToNextMonth = () => {
    setCurrentDate(new Date(currentDate.getFullYear(), currentDate.getMonth() + 1));
  };

  const goToToday = () => {
    setCurrentDate(new Date());
  };

  // Generate calendar days
  const monthStart = startOfMonth(currentDate);
  const monthEnd = endOfMonth(currentDate);
  
  // Get all days including padding from previous/next month
  const calendarStart = new Date(monthStart);
  calendarStart.setDate(calendarStart.getDate() - monthStart.getDay());
  
  const calendarEnd = new Date(monthEnd);
  calendarEnd.setDate(calendarEnd.getDate() + (6 - monthEnd.getDay()));
  
  const calendarDays = eachDayOfInterval({ start: calendarStart, end: calendarEnd });

  const selectedDateEvents = selectedDate ? getEventsForDate(selectedDate) : [];

  const getStatusColor = (status: string) => {
    switch (status?.toLowerCase()) {
      case 'completed':
        return 'bg-success/20 text-success hover:bg-success/30';
      case 'in_progress':
        return 'bg-primary/20 text-primary hover:bg-primary/30';
      case 'pending':
        return 'bg-warning/20 text-warning hover:bg-warning/30';
      default:
        return 'bg-muted text-muted-foreground hover:bg-muted/80';
    }
  };

  return (
    <SidebarProvider>
      <div className="min-h-screen flex w-full bg-background">
        <AppSidebar />
        
        <SidebarInset className="flex-1">
          <header className="sticky top-0 z-10 flex h-16 shrink-0 items-center gap-2 border-b bg-background px-4">
            <SidebarTrigger className="-ml-1" />
            <Separator orientation="vertical" className="h-6" />
            <h1 className="text-xl font-semibold gradient-text flex items-center gap-2">
              <CalendarIcon className="h-6 w-6" />
              Project Calendar
            </h1>
          </header>
          
          <main className="flex-1 p-4 md:p-6 lg:p-8">
        <div className="max-w-7xl mx-auto space-y-6">
          {/* Header */}
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <div>
              <p className="text-muted-foreground">
                Track project creation dates and deadlines
              </p>
            </div>
            
            <Button onClick={() => navigate('/projects')} className="gap-2">
              <Plus className="h-4 w-4" />
              New Project
            </Button>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            {/* Calendar View */}
            <Card className="lg:col-span-2">
              <CardHeader>
                <div className="flex items-center justify-between">
                  <CardTitle className="text-2xl">
                    {format(currentDate, 'MMMM yyyy')}
                  </CardTitle>
                  
                  <div className="flex items-center gap-2">
                    <Button variant="outline" size="sm" onClick={goToToday}>
                      Today
                    </Button>
                    <div className="flex items-center gap-1">
                      <Button 
                        variant="outline" 
                        size="icon"
                        onClick={goToPreviousMonth}
                      >
                        <ChevronLeft className="h-4 w-4" />
                      </Button>
                      <Button 
                        variant="outline" 
                        size="icon"
                        onClick={goToNextMonth}
                      >
                        <ChevronRight className="h-4 w-4" />
                      </Button>
                    </div>
                  </div>
                </div>
              </CardHeader>
              
              <CardContent>
                {isLoading ? (
                  <div className="text-center py-12 text-muted-foreground">
                    Loading calendar...
                  </div>
                ) : (
                  <div className="space-y-4">
                    {/* Weekday headers */}
                    <div className="grid grid-cols-7 gap-2 mb-2">
                      {['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].map(day => (
                        <div 
                          key={day} 
                          className="text-center text-sm font-semibold text-muted-foreground py-2"
                        >
                          {day}
                        </div>
                      ))}
                    </div>
                    
                    {/* Calendar grid */}
                    <div className="grid grid-cols-7 gap-2">
                      {calendarDays.map((day, index) => {
                        const dayEvents = getEventsForDate(day);
                        const isCurrentMonth = isSameMonth(day, currentDate);
                        const isSelected = selectedDate && isSameDay(day, selectedDate);
                        const isTodayDate = isToday(day);
                        
                        return (
                          <button
                            key={index}
                            onClick={() => setSelectedDate(day)}
                            className={`
                              relative min-h-[80px] p-2 rounded-lg border transition-all
                              ${!isCurrentMonth ? 'opacity-40' : ''}
                              ${isSelected ? 'ring-2 ring-primary bg-primary/5' : 'hover:bg-muted/50'}
                              ${isTodayDate ? 'border-primary font-semibold' : 'border-border'}
                            `}
                          >
                            <div className="text-sm mb-1">
                              {format(day, 'd')}
                            </div>
                            
                            {dayEvents.length > 0 && (
                              <div className="space-y-1">
                                {dayEvents.slice(0, 2).map((event, i) => (
                                  <div 
                                    key={i}
                                    className={`text-xs px-1 py-0.5 rounded truncate ${
                                      event.type === 'deadline'
                                        ? 'bg-destructive/20 text-destructive'
                                        : 'bg-primary/20 text-primary'
                                    }`}
                                  >
                                    {event.type === 'deadline' ? '📅' : '✨'} {event.title.slice(0, 10)}
                                  </div>
                                ))}
                                {dayEvents.length > 2 && (
                                  <div className="text-xs text-muted-foreground">
                                    +{dayEvents.length - 2} more
                                  </div>
                                )}
                              </div>
                            )}
                          </button>
                        );
                      })}
                    </div>
                  </div>
                )}
              </CardContent>
            </Card>

            {/* Selected Date Events */}
            <Card>
              <CardHeader>
                <CardTitle className="text-lg">
                  {selectedDate ? format(selectedDate, 'MMMM d, yyyy') : 'Select a date'}
                </CardTitle>
              </CardHeader>
              
              <CardContent>
                <ScrollArea className="h-[600px] pr-4">
                  {selectedDate ? (
                    selectedDateEvents.length > 0 ? (
                      <div className="space-y-3">
                        {selectedDateEvents.map((event) => (
                          <Card 
                            key={event.id}
                            className="cursor-pointer hover:shadow-lg transition-shadow"
                            onClick={() => navigate(`/projects/${event.id.split('-')[0]}`)}
                          >
                            <CardContent className="p-4">
                              <div className="flex items-start justify-between gap-2 mb-2">
                                <h4 className="font-semibold text-sm">
                                  {event.title}
                                </h4>
                                <Badge 
                                  variant="outline" 
                                  className={getStatusColor(event.status)}
                                >
                                  {event.status}
                                </Badge>
                              </div>
                              
                              <div className="flex items-center gap-2 text-xs text-muted-foreground mb-2">
                                {event.type === 'deadline' ? (
                                  <>
                                    <span className="text-destructive">📅 Deadline</span>
                                  </>
                                ) : (
                                  <>
                                    <span className="text-primary">✨ Created</span>
                                  </>
                                )}
                              </div>
                              
                              {event.description && (
                                <p className="text-xs text-muted-foreground line-clamp-2">
                                  {event.description}
                                </p>
                              )}
                            </CardContent>
                          </Card>
                        ))}
                      </div>
                    ) : (
                      <div className="text-center py-8 text-muted-foreground">
                        <CalendarIcon className="h-12 w-12 mx-auto mb-2 opacity-50" />
                        <p>No events on this date</p>
                      </div>
                    )
                  ) : (
                    <div className="text-center py-8 text-muted-foreground">
                      <CalendarIcon className="h-12 w-12 mx-auto mb-2 opacity-50" />
                      <p>Select a date to view events</p>
                    </div>
                  )}
                </ScrollArea>
              </CardContent>
            </Card>
          </div>

          {/* Stats */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <Card>
              <CardContent className="pt-6">
                <div className="text-center">
                  <div className="text-3xl font-bold gradient-text">
                    {projects.length}
                  </div>
                  <p className="text-sm text-muted-foreground mt-1">
                    Total Projects
                  </p>
                </div>
              </CardContent>
            </Card>
            
            <Card>
              <CardContent className="pt-6">
                <div className="text-center">
                  <div className="text-3xl font-bold text-destructive">
                    {projects.filter((p: any) => p.deadline).length}
                  </div>
                  <p className="text-sm text-muted-foreground mt-1">
                    With Deadlines
                  </p>
                </div>
              </CardContent>
            </Card>
            
            <Card>
              <CardContent className="pt-6">
                <div className="text-center">
                  <div className="text-3xl font-bold text-primary">
                    {projects.filter((p: any) => p.status === 'in_progress').length}
                  </div>
                  <p className="text-sm text-muted-foreground mt-1">
                    In Progress
                  </p>
                </div>
              </CardContent>
            </Card>
          </div>
        </div>
          </main>
        </SidebarInset>
      </div>
    </SidebarProvider>
  );
}
