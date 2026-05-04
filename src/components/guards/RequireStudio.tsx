import { ReactNode } from "react";
import { Navigate } from "react-router-dom";
import { useTenant, StudioRole } from "@/lib/tenant-context";
import { FullScreenLoader } from "./RequireAuth";

interface Props { children: ReactNode; roles?: StudioRole[]; }

export function RequireStudio({ children, roles }: Props) {
  const { current, loading } = useTenant();
  if (loading) return <FullScreenLoader />;
  if (!current) return <Navigate to="/onboarding" replace />;
  if (roles && !roles.includes(current.role)) {
    return <Navigate to="/dashboard" replace />;
  }
  return <>{children}</>;
}
