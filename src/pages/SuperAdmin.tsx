import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { formatBRL } from "@/lib/billingService";

interface Overview {
  total_studios: number;
  active_studios: number;
  trialing_studios: number;
  mrr_cents: number;
  arr_cents: number;
  total_active_users: number;
  invoices_overdue: number;
}

export default function SuperAdmin() {
  const [data, setData] = useState<Overview | null>(null);
  const [err, setErr] = useState<string | null>(null);

  useEffect(() => {
    (async () => {
      const { data, error } = await (supabase as any).rpc("get_saas_overview");
      if (error) { setErr(error.message); return; }
      setData((data?.[0] ?? null) as Overview | null);
    })();
  }, []);

  if (err) return <div className="p-8 text-sm text-destructive">{err}</div>;
  if (!data) return <div className="p-8 text-sm text-muted-foreground">Carregando…</div>;

  const items = [
    { label: "Estúdios cadastrados", value: String(data.total_studios) },
    { label: "Assinaturas ativas", value: String(data.active_studios) },
    { label: "Em período de teste", value: String(data.trialing_studios) },
    { label: "Receita mensal", value: formatBRL(data.mrr_cents) },
    { label: "Receita anual projetada", value: formatBRL(data.arr_cents) },
    { label: "Usuários ativos", value: String(data.total_active_users) },
    { label: "Faturas em atraso", value: String(data.invoices_overdue) },
  ];

  return (
    <div className="p-8 max-w-5xl mx-auto">
      <h1 className="text-2xl font-semibold tracking-tight mb-6">Painel da plataforma</h1>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {items.map(i => (
          <Card key={i.label} className="border-border/60">
            <CardHeader className="pb-2">
              <CardTitle className="text-xs font-medium uppercase tracking-wider text-muted-foreground">
                {i.label}
              </CardTitle>
            </CardHeader>
            <CardContent>
              <div className="text-2xl font-semibold">{i.value}</div>
            </CardContent>
          </Card>
        ))}
      </div>
    </div>
  );
}
