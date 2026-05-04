import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useTenant } from "@/lib/tenant-context";
import { useAuth } from "@/lib/auth-context";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { toast } from "sonner";

export default function Notifications() {
  const { current } = useTenant();
  const { user } = useAuth();
  const [items, setItems] = useState<any[]>([]);

  const load = async () => {
    if (!current) return;
    const { data, error } = await supabase.from("notifications").select("*")
      .eq("studio_id", current.studio_id).order("created_at", { ascending: false });
    if (error) { toast.error(error.message); return; }
    setItems(data ?? []);
  };
  useEffect(() => { load(); }, [current]);

  const markRead = async (id: string) => {
    if (!user) return;
    const { error } = await supabase.from("notifications").update({ read_at: new Date().toISOString() }).eq("id", id);
    if (error) toast.error(error.message); else load();
  };

  return (
    <PageShell>
      <PageHeader title="Notificações" subtitle="Atividades e alertas do seu estúdio." />
      <div className="space-y-2">
        {items.length === 0 ? (
          <Card className="p-8 text-center text-muted-foreground">Sem notificações.</Card>
        ) : items.map(n => (
          <Card key={n.id} className={`p-4 flex items-start justify-between gap-4 ${n.read_at ? "opacity-60" : ""}`}>
            <div>
              <div className="font-medium">{n.title}</div>
              {n.body && <div className="text-sm text-muted-foreground mt-1">{n.body}</div>}
              <div className="text-xs text-muted-foreground mt-2">{new Date(n.created_at).toLocaleString("pt-BR")}</div>
            </div>
            {!n.read_at && n.target_user_id === user?.id && (
              <Button size="sm" variant="ghost" onClick={() => markRead(n.id)}>Marcar lida</Button>
            )}
          </Card>
        ))}
      </div>
    </PageShell>
  );
}
