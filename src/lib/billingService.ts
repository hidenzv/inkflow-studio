import { supabase } from "@/integrations/supabase/client";

export const billingService = {
  getSubscription: async (studioId: string) => {
    const { data, error } = await supabase
      .from('studio_subscriptions')
      .select('*')
      .eq('studio_id', studioId)
      .order('started_at', { ascending: false })
      .limit(1);
    if (error) throw error;
    return data?.[0] ?? null;
  },

  getInvoices: async (studioId: string) => {
    const { data, error } = await supabase
      .from('billing_invoices')
      .select('*')
      .eq('studio_id', studioId)
      .order('created_at', { ascending: false });
    if (error) throw error;
    return data;
  },

  createInvoiceManual: async (studioId: string, amount: number, dueDate: string, createdBy: string | null) => {
    const { data, error } = await supabase.rpc('create_invoice_manual', { _studio_id: studioId, _amount: amount, _due_date: dueDate, _created_by: createdBy });
    if (error) throw error;
    return data;
  },

  getSubscriptionStatus: async (studioId: string) => {
    const { data, error } = await supabase.rpc('get_subscription_status', { _studio_id: studioId });
    if (error) throw error;
    return data;
  }
};
