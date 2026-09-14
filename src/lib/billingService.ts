import { supabase } from "@/integrations/supabase/client";

// Loose client alias: billing tables/RPCs are queried dynamically.
const db = supabase as any;

export interface Plan {
  id: string;
  code: string;
  name: string;
  description: string | null;
  price_cents: number;
  currency: string;
  interval: string;
  max_artists: number;
  max_users: number;
  max_appointments_month: number;
  features: string[];
  highlighted: boolean;
  sort_order: number;
}

export interface SubscriptionStatus {
  subscription_id: string;
  plan_code: string;
  plan_name: string;
  price_cents: number;
  status: "trialing" | "active" | "past_due" | "canceled" | "expired";
  trial_ends_at: string | null;
  current_period_end: string | null;
  cancel_at_period_end: boolean;
  max_artists: number;
  max_users: number;
  max_appointments_month: number;
  used_artists: number;
  used_users: number;
  used_appointments_month: number;
}

export interface Invoice {
  id: string;
  amount_cents: number;
  currency: string;
  status: "draft" | "open" | "paid" | "overdue" | "void" | "refunded";
  due_date: string | null;
  paid_at: string | null;
  hosted_invoice_url: string | null;
  description: string | null;
  created_at: string;
}

export const formatBRL = (cents: number) =>
  (cents / 100).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });

export const billingService = {
  listPlans: async (): Promise<Plan[]> => {
    const { data, error } = await db
      .from("plans")
      .select("*")
      .eq("active", true)
      .order("sort_order", { ascending: true });
    if (error) throw error;
    return (data ?? []).map((p: any) => ({
      ...p,
      features: Array.isArray(p.features) ? p.features : [],
    }));
  },

  getSubscriptionStatus: async (studioId: string): Promise<SubscriptionStatus | null> => {
    const { data, error } = await db.rpc("get_subscription_status", { _studio_id: studioId });
    if (error) throw error;
    return (data?.[0] ?? null) as SubscriptionStatus | null;
  },

  getInvoices: async (studioId: string): Promise<Invoice[]> => {
    const { data, error } = await db
      .from("billing_invoices")
      .select("*")
      .eq("studio_id", studioId)
      .order("created_at", { ascending: false });
    if (error) throw error;
    return (data ?? []) as Invoice[];
  },

  changePlan: async (studioId: string, planCode: string) => {
    const { error } = await db.rpc("request_plan_change", {
      _studio_id: studioId,
      _plan_code: planCode,
    });
    if (error) throw error;
  },

  setCancelAtPeriodEnd: async (studioId: string, cancel: boolean) => {
    const { error } = await db.rpc("cancel_subscription", {
      _studio_id: studioId,
      _cancel: cancel,
    });
    if (error) throw error;
  },
};
