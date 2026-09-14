import { NavLink, Outlet, useNavigate } from "react-router-dom";
import { useAuth } from "@/lib/auth-context";
import { useTenant } from "@/lib/tenant-context";
import { Button } from "@/components/ui/button";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Calendar, Users, Scissors, FileText, DollarSign, Bell, Settings, LayoutDashboard, LogOut, Palette, CreditCard } from "lucide-react";

const NAV = [
  { to: "/dashboard", label: "Visão geral", icon: LayoutDashboard, end: true },
  { to: "/dashboard/agenda", label: "Agenda", icon: Calendar },
  { to: "/dashboard/clientes", label: "Clientes", icon: Users },
  { to: "/dashboard/tatuadores", label: "Tatuadores", icon: Palette },
  { to: "/dashboard/servicos", label: "Serviços", icon: Scissors },
  { to: "/dashboard/orcamentos", label: "Orçamentos", icon: FileText },
  { to: "/dashboard/financeiro", label: "Financeiro", icon: DollarSign },
  { to: "/dashboard/notificacoes", label: "Notificações", icon: Bell },
  { to: "/dashboard/assinatura", label: "Assinatura", icon: CreditCard },
  { to: "/dashboard/configuracoes", label: "Configurações", icon: Settings },
];

export default function StudioLayout() {
  const { signOut, user } = useAuth();
  const { current, studios, setCurrent } = useTenant();
  const nav = useNavigate();

  return (
    <div className="grid grid-cols-[260px_1fr] h-screen bg-background">
      <aside className="flex flex-col border-r border-border bg-sidebar text-sidebar-foreground">
        <div className="px-5 py-5 border-b border-sidebar-border">
          <div className="text-base font-semibold">
            <span className="text-primary">ink</span>flow
          </div>
          {studios.length > 1 ? (
            <Select value={current?.studio_id} onValueChange={setCurrent}>
              <SelectTrigger className="mt-3 h-9 bg-sidebar-accent border-sidebar-border"><SelectValue /></SelectTrigger>
              <SelectContent>
                {studios.map(s => <SelectItem key={s.studio_id} value={s.studio_id}>{s.name}</SelectItem>)}
              </SelectContent>
            </Select>
          ) : current && (
            <div className="mt-3 text-xs text-sidebar-foreground/60 truncate">{current.name}</div>
          )}
        </div>

        <nav className="flex-1 overflow-y-auto p-3 space-y-1">
          {NAV.map(({ to, label, icon: Icon, end }) => (
            <NavLink key={to} to={to} end={end}
              className={({ isActive }) =>
                `flex items-center gap-3 rounded-md px-3 py-2 text-sm transition-colors ${
                  isActive
                    ? "bg-sidebar-accent text-sidebar-accent-foreground"
                    : "text-sidebar-foreground/70 hover:bg-sidebar-accent/60 hover:text-sidebar-accent-foreground"
                }`
              }>
              <Icon className="h-4 w-4" />
              {label}
            </NavLink>
          ))}
        </nav>

        <div className="border-t border-sidebar-border p-3 space-y-2">
          <div className="px-2 text-xs text-sidebar-foreground/60 truncate">{user?.email}</div>
          <div className="px-2 text-[10px] uppercase tracking-wider text-primary">{current?.role}</div>
          <Button variant="ghost" size="sm" className="w-full justify-start"
            onClick={async () => { await signOut(); nav("/login"); }}>
            <LogOut className="h-4 w-4 mr-2" /> Sair
          </Button>
        </div>
      </aside>

      <main className="overflow-y-auto">
        <Outlet />
      </main>
    </div>
  );
}
