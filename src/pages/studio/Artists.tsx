import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { Plus } from "lucide-react";
import { toast } from "sonner";

export default function Artists() {
  const { current, hasRole } = useTenant();
  const canEdit = hasRole("studio_owner", "studio_admin");
  const [items, setItems] = useState<any[]>([]);
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ display_name: "", instagram: "", commission_percent: "0" });

  const load = async () => {
    if (!current) return;
    const { data, error } = await supabase.from("artists").select("*").eq("studio_id", current.studio_id).order("created_at", { ascending: false });
    if (error) { toast.error(error.message); return; }
    setItems(data ?? []);
  };
  useEffect(() => { load(); }, [current]);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!current) return;
    const { error } = await supabase.from("artists").insert({
      studio_id: current.studio_id,
      display_name: form.display_name,
      instagram: form.instagram || null,
      commission_percent: Number(form.commission_percent) || 0,
    });
    if (error) { toast.error(error.message); return; }
    toast.success("Tatuador adicionado"); setForm({ display_name: "", instagram: "", commission_percent: "0" }); setOpen(false); load();
  };

  return (
    <PageShell>
      <PageHeader title="Tatuadores" subtitle="Equipe de artistas do seu estúdio."
        actions={canEdit && (
          <Dialog open={open} onOpenChange={setOpen}>
            <DialogTrigger asChild><Button><Plus className="h-4 w-4 mr-2" />Novo tatuador</Button></DialogTrigger>
            <DialogContent>
              <DialogHeader><DialogTitle>Novo tatuador</DialogTitle></DialogHeader>
              <form onSubmit={submit} className="space-y-4">
                <div className="space-y-2"><Label>Nome *</Label>
                  <Input required value={form.display_name} onChange={e => setForm({ ...form, display_name: e.target.value })} /></div>
                <div className="space-y-2"><Label>Instagram</Label>
                  <Input value={form.instagram} onChange={e => setForm({ ...form, instagram: e.target.value })} /></div>
                <div className="space-y-2"><Label>Comissão (%)</Label>
                  <Input type="number" step="0.01" value={form.commission_percent} onChange={e => setForm({ ...form, commission_percent: e.target.value })} /></div>
                <Button type="submit" className="w-full">Salvar</Button>
              </form>
            </DialogContent>
          </Dialog>
        )} />
      <div className="rounded-lg border border-border bg-card">
        <Table>
          <TableHeader><TableRow>
            <TableHead>Nome</TableHead><TableHead>Instagram</TableHead><TableHead>Comissão</TableHead><TableHead>Status</TableHead>
          </TableRow></TableHeader>
          <TableBody>
            {items.length === 0 ? (
              <TableRow><TableCell colSpan={4} className="text-center text-muted-foreground py-8">Nenhum tatuador.</TableCell></TableRow>
            ) : items.map(a => (
              <TableRow key={a.id}>
                <TableCell className="font-medium">{a.display_name}</TableCell>
                <TableCell>{a.instagram ?? "—"}</TableCell>
                <TableCell>{a.commission_percent}%</TableCell>
                <TableCell><Badge variant={a.active ? "default" : "secondary"}>{a.active ? "Ativo" : "Inativo"}</Badge></TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </div>
    </PageShell>
  );
}
