import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { useAuth } from "@/lib/auth-context";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { Plus } from "lucide-react";
import { toast } from "sonner";

interface Client {
  id: string; full_name: string; phone: string | null; email: string | null; created_at: string;
}

export default function Clients() {
  const { current } = useTenant();
  const { user } = useAuth();
  const [items, setItems] = useState<Client[]>([]);
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ full_name: "", phone: "", email: "" });

  const load = async () => {
    if (!current) return;
    const { data, error } = await supabase.from("clients")
      .select("id, full_name, phone, email, created_at")
      .eq("studio_id", current.studio_id).order("created_at", { ascending: false });
    if (error) { toast.error(error.message); return; }
    setItems(data ?? []);
  };
  useEffect(() => { load(); }, [current]);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!current || !user) return;
    const { error } = await supabase.from("clients").insert({
      studio_id: current.studio_id, full_name: form.full_name,
      phone: form.phone || null, email: form.email || null, created_by: user.id,
    });
    if (error) { toast.error(error.message); return; }
    toast.success("Cliente criado");
    setForm({ full_name: "", phone: "", email: "" }); setOpen(false); load();
  };

  return (
    <PageShell>
      <PageHeader title="Clientes" subtitle="Base de clientes do seu estúdio."
        actions={
          <Dialog open={open} onOpenChange={setOpen}>
            <DialogTrigger asChild><Button><Plus className="h-4 w-4 mr-2" />Novo cliente</Button></DialogTrigger>
            <DialogContent>
              <DialogHeader><DialogTitle>Novo cliente</DialogTitle></DialogHeader>
              <form onSubmit={submit} className="space-y-4">
                <div className="space-y-2"><Label>Nome *</Label>
                  <Input required value={form.full_name} onChange={e => setForm({ ...form, full_name: e.target.value })} /></div>
                <div className="space-y-2"><Label>Telefone</Label>
                  <Input value={form.phone} onChange={e => setForm({ ...form, phone: e.target.value })} /></div>
                <div className="space-y-2"><Label>Email</Label>
                  <Input type="email" value={form.email} onChange={e => setForm({ ...form, email: e.target.value })} /></div>
                <Button type="submit" className="w-full">Salvar</Button>
              </form>
            </DialogContent>
          </Dialog>
        } />
      <div className="rounded-lg border border-border bg-card">
        <Table>
          <TableHeader><TableRow>
            <TableHead>Nome</TableHead><TableHead>Telefone</TableHead><TableHead>Email</TableHead><TableHead>Criado em</TableHead>
          </TableRow></TableHeader>
          <TableBody>
            {items.length === 0 ? (
              <TableRow><TableCell colSpan={4} className="text-center text-muted-foreground py-8">Nenhum cliente ainda.</TableCell></TableRow>
            ) : items.map(c => (
              <TableRow key={c.id}>
                <TableCell className="font-medium">{c.full_name}</TableCell>
                <TableCell>{c.phone ?? "—"}</TableCell>
                <TableCell>{c.email ?? "—"}</TableCell>
                <TableCell>{new Date(c.created_at).toLocaleDateString("pt-BR")}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </div>
    </PageShell>
  );
}
