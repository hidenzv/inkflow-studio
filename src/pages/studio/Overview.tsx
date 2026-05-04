import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { Calendar, Users, DollarSign, FileText } from "lucide-react";

export default function Overview() {
  const { current } = useTenant();
  const [stats, setStats] = useState({ clients: 0, artists: 0, upcoming: 0, revenue: 0 });
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!current) return;
    (async () => {
      setLoading(true);
      const sid = current.studio_id;
      const today = new Date().toISOString();
      const [{ count: clients }, { count: artists }, { count: upcoming }, { data: pays }] = await Promise.all([
        supabase.from("clients").select("*", { count: "exact", head: true }).eq("studio_id", sid),
        supabase.from("artists").select("*", { count: "exact", head: true }).eq("studio_id", sid),
        supabase.from("appointments").select("*", { count: "exact", head: true }).eq("studio_id", sid).gte("scheduled_start", today),
        supabase.from("payments").select("amount").eq("studio_id", sid).eq("status", "paid"),
      ]);
      const revenue = (pays ?? []).reduce((s, p: any) => s + Number(p.amount), 0);
      setStats({ clients: clients ?? 0, artists: artists ?? 0, upcoming: upcoming ?? 0, revenue });
      setLoading(false);
    })();
  }, [current]);

  const cards = [
    { label: "Clientes", value: stats.clients, icon: Users },
    { label: "Tatuadores", value: stats.artists, icon: FileText },
    { label: "Agendamentos futuros", value: stats.upcoming, icon: Calendar },
    { label: "Receita confirmada", value: `R$ ${stats.revenue.toFixed(2)}`, icon: DollarSign },
  ];

  return (
    <PageShell>
      <PageHeader title={`Olá, ${current?.name}`} subtitle="Visão geral do seu estúdio em tempo real." />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        {cards.map(c => (
          <Card key={c.label}>
            <CardHeader className="flex flex-row items-center justify-between pb-2">
              <CardTitle className="text-sm font-medium text-muted-foreground">{c.label}</CardTitle>
              <c.icon className="h-4 w-4 text-primary" />
            </CardHeader>
            <CardContent>
              <div className="text-2xl font-semibold">{loading ? "—" : c.value}</div>
            </CardContent>
          </Card>
        ))}
      </div>
    </PageShell>
  );
}
