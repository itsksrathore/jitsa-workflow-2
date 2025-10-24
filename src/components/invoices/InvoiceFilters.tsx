import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Label } from "@/components/ui/label";
import { Card } from "@/components/ui/card";

interface Editor {
  id: string;
  full_name?: string;
  email?: string;
  first_name?: string;
  last_name?: string;
}

interface InvoiceFiltersProps {
  editors: Editor[];
  selectedEditor: string;
  onEditorChange: (value: string) => void;
  selectedMonth: string;
  onMonthChange: (value: string) => void;
  availableMonths: string[];
}

export default function InvoiceFilters({
  editors,
  selectedEditor,
  onEditorChange,
  selectedMonth,
  onMonthChange,
  availableMonths
}: InvoiceFiltersProps) {
  // Debug logging
  console.log('🔧 InvoiceFilters: Received editors:', editors?.length || 0);

  return (
    <Card className="p-6 mb-6">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        {/* Editor Filter */}
        <div className="space-y-2">
          <Label>Filter by Editor</Label>
          {editors.length === 0 ? (
            <div className="p-3 border border-dashed border-muted-foreground/25 rounded-lg text-center">
              <p className="text-sm text-muted-foreground">
                No editors found in database
              </p>
            </div>
          ) : (
            <Select value={selectedEditor} onValueChange={onEditorChange}>
              <SelectTrigger>
                <SelectValue placeholder="All Editors" />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value="all">All Editors</SelectItem>
                {editors.map(editor => {
                  const displayName = editor.full_name || 
                    (editor.first_name && editor.last_name ? `${editor.first_name} ${editor.last_name}` : '') ||
                    editor.email || 
                    'Unknown Editor';
                  return (
                    <SelectItem key={editor.id} value={editor.id}>
                      {displayName}
                    </SelectItem>
                  );
                })}
              </SelectContent>
            </Select>
          )}
        </div>

        {/* Month Filter */}
        <div className="space-y-2">
          <Label>Filter by Month</Label>
          <Select value={selectedMonth} onValueChange={onMonthChange}>
            <SelectTrigger>
              <SelectValue placeholder="All Months" />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="all">All Months</SelectItem>
              {availableMonths.map(month => (
                <SelectItem key={month} value={month}>
                  {month}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
      </div>
    </Card>
  );
}
