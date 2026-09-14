import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { billingService, type Plan } from "@/lib/billingService";
import { PlanCard } from "@/components/billing/PlanCard";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/lib/auth-context";

export default function Plans() {
  const [plans, setPlans] = useState<Plan[]>([]);
  const [loading, setLoading] = useState(true);
  const { user } = useAuth();
  const nav = useNavigate();

  useEffect(() => {
    billingService
      .listPlans()
      .then(setPlans)
      .catch(e => console.error(e))
      .finally(() => setLoading(false));
  }, []);

  return (
    <div className="min-h-screen bg-background">
      <header className="border-b border-border/60">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
          <Link to="/" className="text-base font-semibold">
            <span className="text-primary">ink</span>flow
          </Link>
          <div className="flex gap-2">
            {user ? (
              <Button size="sm" onClick={() => nav("/dashboard/assinatura")}>Minha assinatura</Button>
            ) : (
              <>
                <Button size="sm" variant="ghost" onClick={() => nav("/login")}>Entrar</Button>
                <Button size="sm" onClick={() => nav("/register")}>Criar conta</Button>
              </>
            )}
          </div>
        </div>
      </header>

      <section
        className="px-6 py-16"
        style={{ background: "var(--gradient-hero), hsl(var(--background))" }}
      >
        <div className="mx-auto max-w-3xl text-center">
          <h1 className="text-4xl font-semibold tracking-tight">Planos do InkFlow</h1>
          <p className="mt-3 text-muted-foreground">
            Comece com 14 dias grátis. Troque de plano quando o estúdio crescer, sem burocracia.
          </p>
        </div>
      </section>

      <main className="mx-auto max-w-6xl px-6 pb-20">
        {loading ? (
          <p className="text-sm text-muted-foreground">Carregando planos…</p>
        ) : (
          <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-4">
            {plans.map(p => (
              <PlanCard
                key={p.id}
                plan={p}
                ctaLabel={user ? "Escolher plano" : "Começar grátis"}
                onSelect={() => nav(user ? "/dashboard/assinatura" : "/register")}
              />
            ))}
          </div>
        )}

        <p className="mt-10 text-center text-xs text-muted-foreground">
          Todos os planos incluem agenda, clientes, orçamentos e financeiro. Cancele quando quiser.
        </p>
      </main>
    </div>
  );
}
