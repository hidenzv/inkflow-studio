import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { toast } from "sonner";

export default function Finance() {
  const { current } = useTenant();
  const [items, setItems] = useState<any[]>([]);
  const [totals, setTotals] = useState({ paid: 0, pending: 0 });

  useEffect(() => {
    if (!current) return;
    supabase.from("payments").select("*, clients(full_name)").eq("studio_id", current.studio_id)
      .order("created_at", { ascending: false })
      .then(({ data, error }) => {
        if (error) { toast.error(error.message); return; }
        const list = data ?? [];
        setItems(list);
        setTotals({
          paid: list.filter(p => p.status === "paid").reduce((s, p) => s + Number(p.amount), 0),
          pending: list.filter(p => p.status === "pending").reduce((s, p) => s + Number(p.amount), 0),
        });
      });
  }, [current]);

  return (
    <PageShell>
      <PageHeader title="Financeiro" subtitle="Pagamentos recebidos e pendentes." />
      <div className="grid grid-cols-2 gap-4 mb-6">
        <Card><CardHeader><CardTitle className="text-sm text-muted-foreground">Recebido</CardTitle></CardHeader>
          <CardContent><div className="text-2xl font-semibold text-primary">R$ {totals.paid.toFixed(2)}</div></CardContent></Card>
        <Card><CardHeader><CardTitle className="text-sm text-muted-foreground">A receber</CardTitle></CardHeader>
          <CardContent><div className="text-2xl font-semibold">R$ {totals.pending.toFixed(2)}</div></CardContent></Card>
      </div>
      <div className="rounded-lg border border-border bg-card">
        <Table>
          <TableHeader><TableRow>
            <TableHead>Data</TableHead><TableHead>Cliente</TableHead><TableHead>Método</TableHead>
            <TableHead>Status</TableHead><TableHead>Valor</TableHead>
          </TableRow></TableHeader>
          <TableBody>
            {items.length === 0 ? (
              <TableRow><TableCell colSpan={5} className="text-center text-muted-foreground py-8">Sem movimentações.</TableCell></TableRow>
            ) : items.map(p => (
              <TableRow key={p.id}>
                <TableCell>{new Date(p.created_at).toLocaleDateString("pt-BR")}</TableCell>
                <TableCell>{p.clients?.full_name ?? "—"}</TableCell>
                <TableCell>{p.method}</TableCell>
                <TableCell><Badge variant={p.status === "paid" ? "default" : "secondary"}>{p.status}</Badge></TableCell>
                <TableCell>R$ {Number(p.amount).toFixed(2)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </div>
    </PageShell>
  );
}
