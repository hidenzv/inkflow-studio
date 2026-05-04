import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { Plus } from "lucide-react";
import { toast } from "sonner";

export default function Services() {
  const { current, hasRole } = useTenant();
  const canEdit = hasRole("studio_owner", "studio_admin");
  const [items, setItems] = useState<any[]>([]);
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ name: "", category: "", duration_minutes: "60", base_price: "0" });

  const load = async () => {
    if (!current) return;
    const { data, error } = await supabase.from("services").select("*").eq("studio_id", current.studio_id).order("created_at", { ascending: false });
    if (error) { toast.error(error.message); return; }
    setItems(data ?? []);
  };
  useEffect(() => { load(); }, [current]);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!current) return;
    const { error } = await supabase.from("services").insert({
      studio_id: current.studio_id, name: form.name, category: form.category || null,
      duration_minutes: Number(form.duration_minutes) || 60,
      base_price: Number(form.base_price) || 0,
    });
    if (error) { toast.error(error.message); return; }
    toast.success("Serviço criado"); setForm({ name: "", category: "", duration_minutes: "60", base_price: "0" }); setOpen(false); load();
  };

  return (
    <PageShell>
      <PageHeader title="Serviços" subtitle="Catálogo de serviços oferecidos."
        actions={canEdit && (
          <Dialog open={open} onOpenChange={setOpen}>
            <DialogTrigger asChild><Button><Plus className="h-4 w-4 mr-2" />Novo serviço</Button></DialogTrigger>
            <DialogContent>
              <DialogHeader><DialogTitle>Novo serviço</DialogTitle></DialogHeader>
              <form onSubmit={submit} className="space-y-4">
                <div className="space-y-2"><Label>Nome *</Label>
                  <Input required value={form.name} onChange={e => setForm({ ...form, name: e.target.value })} /></div>
                <div className="space-y-2"><Label>Categoria</Label>
                  <Input value={form.category} onChange={e => setForm({ ...form, category: e.target.value })} /></div>
                <div className="grid grid-cols-2 gap-3">
                  <div className="space-y-2"><Label>Duração (min)</Label>
                    <Input type="number" value={form.duration_minutes} onChange={e => setForm({ ...form, duration_minutes: e.target.value })} /></div>
                  <div className="space-y-2"><Label>Preço base (R$)</Label>
                    <Input type="number" step="0.01" value={form.base_price} onChange={e => setForm({ ...form, base_price: e.target.value })} /></div>
                </div>
                <Button type="submit" className="w-full">Salvar</Button>
              </form>
            </DialogContent>
          </Dialog>
        )} />
      <div className="rounded-lg border border-border bg-card">
        <Table>
          <TableHeader><TableRow>
            <TableHead>Nome</TableHead><TableHead>Categoria</TableHead><TableHead>Duração</TableHead><TableHead>Preço base</TableHead>
          </TableRow></TableHeader>
          <TableBody>
            {items.length === 0 ? (
              <TableRow><TableCell colSpan={4} className="text-center text-muted-foreground py-8">Nenhum serviço cadastrado.</TableCell></TableRow>
            ) : items.map(s => (
              <TableRow key={s.id}>
                <TableCell className="font-medium">{s.name}</TableCell>
                <TableCell>{s.category ?? "—"}</TableCell>
                <TableCell>{s.duration_minutes} min</TableCell>
                <TableCell>R$ {Number(s.base_price).toFixed(2)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </div>
    </PageShell>
  );
}
