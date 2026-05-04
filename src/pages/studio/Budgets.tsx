import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { toast } from "sonner";

export default function Budgets() {
  const { current } = useTenant();
  const [items, setItems] = useState<any[]>([]);
  useEffect(() => {
    if (!current) return;
    supabase.from("budgets").select("*, clients(full_name)").eq("studio_id", current.studio_id)
      .order("created_at", { ascending: false })
      .then(({ data, error }) => { if (error) toast.error(error.message); else setItems(data ?? []); });
  }, [current]);

  return (
    <PageShell>
      <PageHeader title="Orçamentos" subtitle="Propostas e orçamentos enviados aos clientes." />
      <div className="rounded-lg border border-border bg-card">
        <Table>
          <TableHeader><TableRow>
            <TableHead>Título</TableHead><TableHead>Cliente</TableHead><TableHead>Valor</TableHead>
            <TableHead>Validade</TableHead><TableHead>Status</TableHead>
          </TableRow></TableHeader>
          <TableBody>
            {items.length === 0 ? (
              <TableRow><TableCell colSpan={5} className="text-center text-muted-foreground py-8">Nenhum orçamento.</TableCell></TableRow>
            ) : items.map(b => (
              <TableRow key={b.id}>
                <TableCell className="font-medium">{b.title}</TableCell>
                <TableCell>{b.clients?.full_name ?? "—"}</TableCell>
                <TableCell>R$ {Number(b.estimated_price).toFixed(2)}</TableCell>
                <TableCell>{b.valid_until ? new Date(b.valid_until).toLocaleDateString("pt-BR") : "—"}</TableCell>
                <TableCell><Badge variant="secondary">{b.status}</Badge></TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </div>
    </PageShell>
  );
}
