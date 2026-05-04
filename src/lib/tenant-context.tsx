import { createContext, useContext, useEffect, useState, ReactNode, useCallback } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useAuth } from "./auth-context";
import type { Database } from "@/integrations/supabase/types";

export type StudioRole = Database["public"]["Enums"]["app_role"];

export interface StudioMembership {
  studio_id: string;
  name: string;
  slug: string;
  role: StudioRole;
  status: Database["public"]["Enums"]["studio_status"];
  plan: Database["public"]["Enums"]["studio_plan"];
}

interface TenantCtx {
  studios: StudioMembership[];
  current: StudioMembership | null;
  setCurrent: (studioId: string) => void;
  loading: boolean;
  refresh: () => Promise<void>;
  hasRole: (...roles: StudioRole[]) => boolean;
}

const Ctx = createContext<TenantCtx>({
  studios: [], current: null, setCurrent: () => {}, loading: true,
  refresh: async () => {}, hasRole: () => false,
});

const STORAGE_KEY = "tt.current_studio_id";

export function TenantProvider({ children }: { children: ReactNode }) {
  const { user, loading: authLoading } = useAuth();
  const [studios, setStudios] = useState<StudioMembership[]>([]);
  const [current, setCurrentState] = useState<StudioMembership | null>(null);
  const [loading, setLoading] = useState(true);

  const refresh = useCallback(async () => {
    if (!user) { setStudios([]); setCurrentState(null); setLoading(false); return; }
    setLoading(true);
    const { data, error } = await supabase.rpc("my_studios");
    if (error) { console.error(error); setLoading(false); return; }
    const list = (data ?? []) as StudioMembership[];
    setStudios(list);
    const stored = localStorage.getItem(STORAGE_KEY);
    const found = list.find(s => s.studio_id === stored) ?? list[0] ?? null;
    setCurrentState(found);
    if (found) localStorage.setItem(STORAGE_KEY, found.studio_id);
    setLoading(false);
  }, [user]);

  useEffect(() => {
    if (authLoading) return;
    refresh();
  }, [authLoading, refresh]);

  const setCurrent = (studioId: string) => {
    const found = studios.find(s => s.studio_id === studioId);
    if (found) {
      setCurrentState(found);
      localStorage.setItem(STORAGE_KEY, studioId);
    }
  };

  const hasRole = (...roles: StudioRole[]) =>
    !!current && roles.includes(current.role);

  return (
    <Ctx.Provider value={{ studios, current, setCurrent, loading, refresh, hasRole }}>
      {children}
    </Ctx.Provider>
  );
}

export const useTenant = () => useContext(Ctx);
