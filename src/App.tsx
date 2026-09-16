import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { BrowserRouter, Route, Routes } from "react-router-dom";
import { Toaster as Sonner } from "@/components/ui/sonner";
import { Toaster } from "@/components/ui/toaster";
import { TooltipProvider } from "@/components/ui/tooltip";

import { AuthProvider } from "@/lib/auth-context";
import { TenantProvider } from "@/lib/tenant-context";
import { RequireAuth } from "@/components/guards/RequireAuth";
import { RequireStudio } from "@/components/guards/RequireStudio";
import { SuperAdminGuard } from "@/components/guards/SuperAdminGuard";
import SuperAdmin from "@/pages/SuperAdmin";

import Landing from "./pages/Landing";
import Login from "./pages/Login";
import Register from "./pages/Register";
import Onboarding from "./pages/Onboarding";
import Plans from "./pages/Plans";
import NotFound from "./pages/NotFound";

import StudioLayout from "./components/studio/StudioLayout";
import Overview from "./pages/studio/Overview";
import Appointments from "./pages/studio/Appointments";
import Clients from "./pages/studio/Clients";
import Artists from "./pages/studio/Artists";
import Services from "./pages/studio/Services";
import Budgets from "./pages/studio/Budgets";
import Finance from "./pages/studio/Finance";
import Notifications from "./pages/studio/Notifications";
import Settings from "./pages/studio/Settings";
import Billing from "./pages/studio/Billing";

const queryClient = new QueryClient();

const App = () => (
  <QueryClientProvider client={queryClient}>
    <TooltipProvider>
      <Toaster />
      <Sonner />
      <BrowserRouter>
        <AuthProvider>
          <TenantProvider>
            <Routes>
              <Route path="/" element={<Landing />} />
              <Route path="/login" element={<Login />} />
              <Route path="/register" element={<Register />} />
              <Route path="/planos" element={<Plans />} />

              <Route path="/onboarding" element={
                <RequireAuth><Onboarding /></RequireAuth>
              } />

              <Route path="/dashboard" element={
                <RequireAuth><RequireStudio><StudioLayout /></RequireStudio></RequireAuth>
              }>
                <Route index element={<Overview />} />
                <Route path="agenda" element={<Appointments />} />
                <Route path="clientes" element={<Clients />} />
                <Route path="tatuadores" element={<Artists />} />
                <Route path="servicos" element={<Services />} />
                <Route path="orcamentos" element={<Budgets />} />
                <Route path="financeiro" element={<Finance />} />
                <Route path="notificacoes" element={<Notifications />} />
                <Route path="assinatura" element={<Billing />} />
                <Route path="configuracoes" element={<Settings />} />
              </Route>

              <Route path="/super-admin" element={
                <RequireAuth><SuperAdminGuard><SuperAdmin /></SuperAdminGuard></RequireAuth>
              } />

              <Route path="*" element={<NotFound />} />
            </Routes>
          </TenantProvider>
        </AuthProvider>
      </BrowserRouter>
    </TooltipProvider>
  </QueryClientProvider>
);

export default App;
