import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";

export default function SuperAdmin() {
  const [data, setData] = useState<any>(null);
  useEffect(() => {
    (async () => {
      const { data, error } = await supabase.rpc('get_saas_overview');
      if (error) { console.error(error); return; }
      setData(data?.[0] ?? data);
    })();
  }, []);

  if (!data) return <div className="p-8">Carregando...</div>;

  return (
    <div className="p-8">
      <Card>
        <CardHeader>
          <CardTitle>Painel Super Admin</CardTitle>
        </CardHeader>
        <CardContent>
          <div className="grid grid-cols-2 gap-4">
            <div>Total studios: {data.total_studios}</div>
            <div>Active studios: {data.active_studios}</div>
            <div>MRR: R$ {data.mrr}</div>
            <div>ARR: R$ {data.arr}</div>
            <div>Total active users: {data.total_active_users}</div>
            <div>Invoices overdue: {data.invoices_overdue}</div>
          </div>
        </CardContent>
      </Card>
    </div>
  );
}
