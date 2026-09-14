import { Check } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardFooter, CardHeader } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { formatBRL, type Plan } from "@/lib/billingService";

interface Props {
  plan: Plan;
  currentCode?: string | null;
  ctaLabel?: string;
  busy?: boolean;
  disabled?: boolean;
  onSelect?: (plan: Plan) => void;
}

export function PlanCard({ plan, currentCode, ctaLabel, busy, disabled, onSelect }: Props) {
  const isCurrent = currentCode === plan.code;

  return (
    <Card
      className={`relative flex flex-col ${
        plan.highlighted ? "border-primary/60 shadow-[var(--shadow-glow)]" : "border-border/60"
      }`}
    >
      {plan.highlighted && (
        <Badge className="absolute -top-2.5 left-6">Mais escolhido</Badge>
      )}
      <CardHeader className="pb-3">
        <div className="flex items-center justify-between gap-2">
          <h3 className="text-lg font-semibold">{plan.name}</h3>
          {isCurrent && <span className="text-[10px] uppercase tracking-wider text-primary">Plano atual</span>}
        </div>
        <p className="text-sm text-muted-foreground">{plan.description}</p>
        <div className="pt-3">
          <span className="text-3xl font-semibold">{formatBRL(plan.price_cents)}</span>
          <span className="text-sm text-muted-foreground">/mês</span>
        </div>
      </CardHeader>

      <CardContent className="flex-1 space-y-2.5">
        <ul className="space-y-2 text-sm">
          <li className="flex gap-2">
            <Check className="h-4 w-4 mt-0.5 text-primary shrink-0" />
            {plan.max_artists >= 999 ? "Tatuadores ilimitados" : `Até ${plan.max_artists} tatuador(es)`}
          </li>
          <li className="flex gap-2">
            <Check className="h-4 w-4 mt-0.5 text-primary shrink-0" />
            {plan.max_users >= 999 ? "Equipe ilimitada" : `Até ${plan.max_users} usuários na equipe`}
          </li>
          <li className="flex gap-2">
            <Check className="h-4 w-4 mt-0.5 text-primary shrink-0" />
            {plan.max_appointments_month >= 99999
              ? "Agendamentos ilimitados"
              : `${plan.max_appointments_month} agendamentos/mês`}
          </li>
          {plan.features.map(f => (
            <li key={f} className="flex gap-2">
              <Check className="h-4 w-4 mt-0.5 text-primary shrink-0" />
              {f}
            </li>
          ))}
        </ul>
      </CardContent>

      <CardFooter>
        <Button
          className="w-full"
          variant={plan.highlighted ? "default" : "secondary"}
          disabled={isCurrent || busy || disabled}
          onClick={() => onSelect?.(plan)}
        >
          {isCurrent ? "Seu plano" : ctaLabel ?? "Escolher plano"}
        </Button>
      </CardFooter>
    </Card>
  );
}
