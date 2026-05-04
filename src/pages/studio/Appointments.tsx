import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { useAuth } from "@/lib/auth-context";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { Plus } from "lucide-react";
import { toast } from "sonner";

const STATUS_LABEL: Record<string, string> = {
  scheduled: "Agendado", confirmed: "Confirmado", in_progress: "Em andamento",
  completed: "Concluído", cancelled: "Cancelado", no_show: "Faltou",
};

export default function Appointments() {
  const { current } = useTenant();
  const { user } = useAuth();
  const [items, setItems] = useState<any[]>([]);
  const [clients, setClients] = useState<any[]>([]);
  const [artists, setArtists] = useState<any[]>([]);
  const [services, setServices] = useState<any[]>([]);
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({
    client_id: "", artist_id: "", service_id: "",
    scheduled_start: "", scheduled_end: "", price: "0", notes: "",
  });

  const load = async () => {
    if (!current) return;
    const sid = current.studio_id;
    const [appts, c, a, s] = await Promise.all([
      supabase.from("appointments").select("*, clients(full_name), artists(display_name), services(name)")
        .eq("studio_id", sid).order("scheduled_start", { ascending: false }),
      supabase.from("clients").select("id, full_name").eq("studio_id", sid),
      supabase.from("artists").select("id, display_name").eq("studio_id", sid).eq("active", true),
      supabase.from("services").select("id, name, duration_minutes, base_price").eq("studio_id", sid).eq("active", true),
    ]);
    if (appts.error) { toast.error(appts.error.message); return; }
    setItems(appts.data ?? []); setClients(c.data ?? []); setArtists(a.data ?? []); setServices(s.data ?? []);
  };
  useEffect(() => { load(); }, [current]);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!current || !user) return;
    if (!form.scheduled_start || !form.scheduled_end) { toast.error("Defina início e fim"); return; }
    const { error } = await supabase.from("appointments").insert({
      studio_id: current.studio_id,
      client_id: form.client_id || null,
      artist_id: form.artist_id || null,
      service_id: form.service_id || null,
      scheduled_start: new Date(form.scheduled_start).toISOString(),
      scheduled_end: new Date(form.scheduled_end).toISOString(),
      price: Number(form.price) || 0,
      notes: form.notes || null,
      created_by: user.id,
    });
    if (error) { toast.error(error.message); return; }
    toast.success("Agendamento criado");
    setForm({ client_id: "", artist_id: "", service_id: "", scheduled_start: "", scheduled_end: "", price: "0", notes: "" });
    setOpen(false); load();
  };

  return (
    <PageShell>
      <PageHeader title="Agenda" subtitle="Sessões agendadas do estúdio."
        actions={
          <Dialog open={open} onOpenChange={setOpen}>
            <DialogTrigger asChild><Button><Plus className="h-4 w-4 mr-2" />Novo agendamento</Button></DialogTrigger>
            <DialogContent className="max-w-lg">
              <DialogHeader><DialogTitle>Novo agendamento</DialogTitle></DialogHeader>
              <form onSubmit={submit} className="space-y-4">
                <div className="space-y-2"><Label>Cliente</Label>
                  <Select value={form.client_id} onValueChange={v => setForm({ ...form, client_id: v })}>
                    <SelectTrigger><SelectValue placeholder="Selecione" /></SelectTrigger>
                    <SelectContent>{clients.map(c => <SelectItem key={c.id} value={c.id}>{c.full_name}</SelectItem>)}</SelectContent>
                  </Select></div>
                <div className="grid grid-cols-2 gap-3">
                  <div className="space-y-2"><Label>Tatuador</Label>
                    <Select value={form.artist_id} onValueChange={v => setForm({ ...form, artist_id: v })}>
                      <SelectTrigger><SelectValue placeholder="Selecione" /></SelectTrigger>
                      <SelectContent>{artists.map(a => <SelectItem key={a.id} value={a.id}>{a.display_name}</SelectItem>)}</SelectContent>
                    </Select></div>
                  <div className="space-y-2"><Label>Serviço</Label>
                    <Select value={form.service_id} onValueChange={v => {
                      const svc = services.find(s => s.id === v);
                      setForm({ ...form, service_id: v, price: svc ? String(svc.base_price) : form.price });
                    }}>
                      <SelectTrigger><SelectValue placeholder="Selecione" /></SelectTrigger>
                      <SelectContent>{services.map(s => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}</SelectContent>
                    </Select></div>
                </div>
                <div className="grid grid-cols-2 gap-3">
                  <div className="space-y-2"><Label>Início</Label>
                    <Input type="datetime-local" required value={form.scheduled_start} onChange={e => setForm({ ...form, scheduled_start: e.target.value })} /></div>
                  <div className="space-y-2"><Label>Fim</Label>
                    <Input type="datetime-local" required value={form.scheduled_end} onChange={e => setForm({ ...form, scheduled_end: e.target.value })} /></div>
                </div>
                <div className="space-y-2"><Label>Preço (R$)</Label>
                  <Input type="number" step="0.01" value={form.price} onChange={e => setForm({ ...form, price: e.target.value })} /></div>
                <Button type="submit" className="w-full">Agendar</Button>
              </form>
            </DialogContent>
          </Dialog>
        } />
      <div className="rounded-lg border border-border bg-card">
        <Table>
          <TableHeader><TableRow>
            <TableHead>Quando</TableHead><TableHead>Cliente</TableHead><TableHead>Tatuador</TableHead>
            <TableHead>Serviço</TableHead><TableHead>Status</TableHead><TableHead>Valor</TableHead>
          </TableRow></TableHeader>
          <TableBody>
            {items.length === 0 ? (
              <TableRow><TableCell colSpan={6} className="text-center text-muted-foreground py-8">Nenhum agendamento.</TableCell></TableRow>
            ) : items.map(a => (
              <TableRow key={a.id}>
                <TableCell>{new Date(a.scheduled_start).toLocaleString("pt-BR")}</TableCell>
                <TableCell>{a.clients?.full_name ?? "—"}</TableCell>
                <TableCell>{a.artists?.display_name ?? "—"}</TableCell>
                <TableCell>{a.services?.name ?? "—"}</TableCell>
                <TableCell><Badge variant="secondary">{STATUS_LABEL[a.status] ?? a.status}</Badge></TableCell>
                <TableCell>R$ {Number(a.price).toFixed(2)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </div>
    </PageShell>
  );
}
