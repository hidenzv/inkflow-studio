import { Link } from "react-router-dom";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/lib/auth-context";

export default function Landing() {
  const { user } = useAuth();
  return (
    <div className="min-h-screen" style={{ background: "var(--gradient-hero), hsl(var(--background))" }}>
      <header className="container flex items-center justify-between py-6">
        <div className="text-lg font-semibold tracking-tight">
          <span className="text-primary">ink</span>flow
        </div>
        <nav className="flex items-center gap-3">
          {user ? (
            <Link to="/dashboard"><Button>Acessar painel</Button></Link>
          ) : (
            <>
              <Link to="/planos"><Button variant="ghost">Planos</Button></Link>
              <Link to="/login"><Button variant="ghost">Entrar</Button></Link>
              <Link to="/register"><Button>Criar estúdio</Button></Link>
            </>
          )}
        </nav>
      </header>

      <main className="container py-24 md:py-32">
        <div className="max-w-3xl">
          <span className="inline-flex items-center rounded-full border border-border bg-card/50 px-3 py-1 text-xs text-muted-foreground">
            Plataforma SaaS multi-tenant para estúdios de tatuagem
          </span>
          <h1 className="mt-6 text-5xl md:text-7xl font-semibold tracking-tight leading-[1.05]">
            O sistema operacional do<br />
            <span className="text-primary">seu estúdio</span> de tatuagem.
          </h1>
          <p className="mt-6 text-lg text-muted-foreground max-w-xl">
            Agenda, clientes, orçamentos, financeiro e tatuadores em um único painel.
            Cada estúdio com seu ambiente isolado, seguro e independente.
          </p>
          <div className="mt-10 flex gap-3">
            <Link to="/register">
              <Button size="lg" className="shadow-[var(--shadow-glow)]">Começar grátis</Button>
            </Link>
            <Link to="/login"><Button size="lg" variant="outline">Já tenho conta</Button></Link>
          </div>
        </div>
      </main>
    </div>
  );
}
