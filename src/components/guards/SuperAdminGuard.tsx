import { ReactNode, useEffect, useState } from "react";
import { Navigate } from "react-router-dom";
import { useAuth } from "@/lib/auth-context";
import { supabase } from "@/integrations/supabase/client";
import { FullScreenLoader } from "./RequireAuth";

export function SuperAdminGuard({ children }: { children: ReactNode }) {
  const { user, loading } = useAuth();
  const [ok, setOk] = useState<boolean | null>(null);

  useEffect(() => {
    if (loading) return;
    if (!user) { setOk(false); return; }
    (async () => {
      try {
        const { data, error } = await supabase.rpc('is_super_admin', { _user_id: user.id });
        if (error) { setOk(false); return; }
        setOk(data === true);
      } catch (e) {
        setOk(false);
      }
    })();
  }, [user, loading]);

  if (loading || ok === null) return <FullScreenLoader />;
  if (!ok) return <Navigate to="/dashboard" replace />;
  return <>{children}</>;
}

export default SuperAdminGuard;
