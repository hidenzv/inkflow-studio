import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { toast } from "sonner";

export default function Settings() {
  const { current, hasRole, refresh } = useTenant();
  const canEdit = hasRole("studio_owner", "studio_admin");
  const [form, setForm] = useState({ name: "", phone: "", email: "", city: "", state: "", address: "" });
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!current) return;
    supabase.from("studios").select("*").eq("id", current.studio_id).maybeSingle()
      .then(({ data }) => {
        if (data) setForm({
          name: data.name ?? "", phone: data.phone ?? "", email: data.email ?? "",
          city: data.city ?? "", state: data.state ?? "", address: data.address ?? "",
        });
      });
  }, [current]);

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!current) return;
    setBusy(true);
    const { error } = await supabase.from("studios").update(form).eq("id", current.studio_id);
    setBusy(false);
    if (error) { toast.error(error.message); return; }
    toast.success("Salvo"); refresh();
  };

  return (
    <PageShell>
      <PageHeader title="Configurações" subtitle="Dados do estúdio e preferências." />
      <Card>
        <CardHeader><CardTitle>Dados do estúdio</CardTitle></CardHeader>
        <CardContent>
          <form onSubmit={save} className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div className="md:col-span-2 space-y-2"><Label>Nome</Label>
              <Input value={form.name} disabled={!canEdit} onChange={e => setForm({ ...form, name: e.target.value })} /></div>
            <div className="space-y-2"><Label>Telefone</Label>
              <Input value={form.phone} disabled={!canEdit} onChange={e => setForm({ ...form, phone: e.target.value })} /></div>
            <div className="space-y-2"><Label>Email</Label>
              <Input type="email" value={form.email} disabled={!canEdit} onChange={e => setForm({ ...form, email: e.target.value })} /></div>
            <div className="space-y-2"><Label>Cidade</Label>
              <Input value={form.city} disabled={!canEdit} onChange={e => setForm({ ...form, city: e.target.value })} /></div>
            <div className="space-y-2"><Label>UF</Label>
              <Input maxLength={2} value={form.state} disabled={!canEdit} onChange={e => setForm({ ...form, state: e.target.value.toUpperCase() })} /></div>
            <div className="md:col-span-2 space-y-2"><Label>Endereço</Label>
              <Input value={form.address} disabled={!canEdit} onChange={e => setForm({ ...form, address: e.target.value })} /></div>
            {canEdit && <div className="md:col-span-2"><Button type="submit" disabled={busy}>{busy ? "Salvando..." : "Salvar"}</Button></div>}
          </form>
        </CardContent>
      </Card>
    </PageShell>
  );
}
