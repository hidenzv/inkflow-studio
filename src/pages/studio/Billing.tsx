import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { PageHeader, PageShell } from "@/components/studio/PageShell";
import { PlanCard } from "@/components/billing/PlanCard";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import {
  AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent,
  AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { useTenant } from "@/lib/tenant-context";
import {
  billingService, formatBRL, type Invoice, type Plan, type SubscriptionStatus,
} from "@/lib/billingService";

const STATUS_LABEL: Record<string, string> = {
  trialing: "Período de teste",
  active: "Ativa",
  past_due: "Pagamento pendente",
  canceled: "Cancelada",
  expired: "Expirada",
};

const INVOICE_LABEL: Record<string, string> = {
  draft: "Rascunho", open: "Aberta", paid: "Paga",
  overdue: "Em atraso", void: "Cancelada", refunded: "Reembolsada",
};

const fmtDate = (v: string | null) =>
  v ? new Date(v).toLocaleDateString("pt-BR") : "—";

function UsageRow({ label, used, max }: { label: string; used: number; max: number }) {
  const unlimited = max >= 999;
  const pct = unlimited ? 0 : Math.min(100, Math.round((used / Math.max(max, 1)) * 100));
  return (
    <div className="space-y-1.5">
      <div className="flex justify-between text-sm">
        <span className="text-muted-foreground">{label}</span>
        <span className="font-medium">{unlimited ? `${used} / ilimitado` : `${used} / ${max}`}</span>
      </div>
      {!unlimited && <Progress value={pct} className="h-1.5" />}
    </div>
  );
}

export default function Billing() {
  const { current, hasRole } = useTenant();
  const studioId = current?.studio_id;
  const canManage = hasRole("studio_owner", "studio_admin");
  const isOwner = hasRole("studio_owner");

  const [sub, setSub] = useState<SubscriptionStatus | null>(null);
  const [plans, setPlans] = useState<Plan[]>([]);
  const [invoices, setInvoices] = useState<Invoice[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [pending, setPending] = useState<Plan | null>(null);

  const load = useCallback(async () => {
    if (!studioId) return;
    setLoading(true);
    try {
      const [s, p, i] = await Promise.all([
        billingService.getSubscriptionStatus(studioId),
        billingService.listPlans(),
        billingService.getInvoices(studioId),
      ]);
      setSub(s); setPlans(p); setInvoices(i);
    } catch (e: any) {
      toast.error(e.message ?? "Não foi possível carregar sua assinatura");
    } finally {
      setLoading(false);
    }
  }, [studioId]);

  useEffect(() => { load(); }, [load]);

  const confirmChange = async () => {
    if (!studioId || !pending) return;
    setBusy(true);
    try {
      await billingService.changePlan(studioId, pending.code);
      toast.success(`Plano alterado para ${pending.name}`);
      setPending(null);
      await load();
    } catch (e: any) {
      toast.error(e.message ?? "Não foi possível alterar o plano");
    } finally {
      setBusy(false);
    }
  };

  const toggleCancel = async () => {
    if (!studioId || !sub) return;
    setBusy(true);
    try {
      await billingService.setCancelAtPeriodEnd(studioId, !sub.cancel_at_period_end);
      toast.success(sub.cancel_at_period_end
        ? "Cancelamento desfeito. Sua assinatura continua ativa."
        : "Assinatura será encerrada no fim do período atual.");
      await load();
    } catch (e: any) {
      toast.error(e.message ?? "Não foi possível atualizar a assinatura");
    } finally {
      setBusy(false);
    }
  };

  const currentIndex = plans.findIndex(p => p.code === sub?.plan_code);

  return (
    <PageShell>
      <PageHeader
        title="Assinatura e cobrança"
        subtitle="Acompanhe seu plano, mude de plano e veja suas faturas."
      />

      {loading ? (
        <p className="text-sm text-muted-foreground">Carregando…</p>
      ) : (
        <div className="space-y-8">
          <div className="grid gap-6 lg:grid-cols-3">
            <Card className="border-border/60 lg:col-span-2">
              <CardHeader className="pb-3">
                <div className="flex items-center justify-between gap-3">
                  <CardTitle className="text-base">Plano atual</CardTitle>
                  {sub && <Badge variant="secondary">{STATUS_LABEL[sub.status] ?? sub.status}</Badge>}
                </div>
              </CardHeader>
              <CardContent className="space-y-5">
                {sub ? (
                  <>
                    <div className="flex flex-wrap items-end gap-x-3 gap-y-1">
                      <span className="text-2xl font-semibold">{sub.plan_name}</span>
                      <span className="text-muted-foreground">
                        {formatBRL(sub.price_cents)}/mês
                      </span>
                    </div>

                    <div className="grid gap-1 text-sm text-muted-foreground sm:grid-cols-2">
                      {sub.status === "trialing" && (
                        <div>Teste grátis até <span className="text-foreground">{fmtDate(sub.trial_ends_at)}</span></div>
                      )}
                      <div>
                        {sub.cancel_at_period_end ? "Encerra em " : "Próxima renovação em "}
                        <span className="text-foreground">{fmtDate(sub.current_period_end)}</span>
                      </div>
                    </div>

                    <div className="space-y-3 pt-2">
                      <UsageRow label="Tatuadores" used={sub.used_artists} max={sub.max_artists} />
                      <UsageRow label="Usuários da equipe" used={sub.used_users} max={sub.max_users} />
                      <UsageRow label="Agendamentos neste mês" used={sub.used_appointments_month} max={sub.max_appointments_month} />
                    </div>

                    {isOwner && (
                      <Button variant="outline" size="sm" disabled={busy} onClick={toggleCancel}>
                        {sub.cancel_at_period_end ? "Manter assinatura" : "Cancelar no fim do período"}
                      </Button>
                    )}
                  </>
                ) : (
                  <p className="text-sm text-muted-foreground">
                    Nenhuma assinatura encontrada para este estúdio.
                  </p>
                )}
              </CardContent>
            </Card>

            <Card className="border-border/60">
              <CardHeader className="pb-3">
                <CardTitle className="text-base">Pagamento</CardTitle>
              </CardHeader>
              <CardContent className="space-y-3 text-sm text-muted-foreground">
                <p>
                  As mudanças de plano são aplicadas na hora e ficam registradas nas suas faturas.
                </p>
                <p>
                  O pagamento com cartão ainda não está ativo — assim que a cobrança online for
                  habilitada, as faturas passam a ser pagas por aqui.
                </p>
              </CardContent>
            </Card>
          </div>

          <div>
            <h2 className="mb-4 text-lg font-semibold tracking-tight">Mudar de plano</h2>
            {!canManage && (
              <p className="mb-4 text-sm text-muted-foreground">
                Somente o proprietário ou administrador do estúdio pode mudar de plano.
              </p>
            )}
            <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-4">
              {plans.map((p, idx) => (
                <PlanCard
                  key={p.id}
                  plan={p}
                  currentCode={sub?.plan_code}
                  disabled={!canManage}
                  busy={busy}
                  ctaLabel={currentIndex >= 0 && idx < currentIndex ? "Fazer downgrade" : "Fazer upgrade"}
                  onSelect={setPending}
                />
              ))}
            </div>
          </div>

          <div>
            <h2 className="mb-4 text-lg font-semibold tracking-tight">Histórico de faturas</h2>
            <Card className="border-border/60">
              <CardContent className="p-0">
                {invoices.length === 0 ? (
                  <p className="p-6 text-sm text-muted-foreground">
                    Nenhuma fatura emitida até agora.
                  </p>
                ) : (
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Emissão</TableHead>
                        <TableHead>Descrição</TableHead>
                        <TableHead>Vencimento</TableHead>
                        <TableHead>Situação</TableHead>
                        <TableHead className="text-right">Valor</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {invoices.map(inv => (
                        <TableRow key={inv.id}>
                          <TableCell>{fmtDate(inv.created_at)}</TableCell>
                          <TableCell>{inv.description ?? "Assinatura InkFlow"}</TableCell>
                          <TableCell>{fmtDate(inv.due_date)}</TableCell>
                          <TableCell>
                            <Badge variant={inv.status === "paid" ? "secondary" : inv.status === "overdue" ? "destructive" : "outline"}>
                              {INVOICE_LABEL[inv.status] ?? inv.status}
                            </Badge>
                          </TableCell>
                          <TableCell className="text-right font-medium">
                            {formatBRL(inv.amount_cents)}
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                )}
              </CardContent>
            </Card>
          </div>
        </div>
      )}

      <AlertDialog open={!!pending} onOpenChange={o => !o && setPending(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Confirmar mudança de plano</AlertDialogTitle>
            <AlertDialogDescription>
              Seu estúdio passará para o plano {pending?.name} por{" "}
              {pending ? formatBRL(pending.price_cents) : ""} por mês. Os limites de tatuadores,
              equipe e agendamentos são ajustados na hora.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={busy}>Voltar</AlertDialogCancel>
            <AlertDialogAction disabled={busy} onClick={confirmChange}>Confirmar</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </PageShell>
  );
}
