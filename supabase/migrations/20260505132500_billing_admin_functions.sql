-- Billing admin functions: create_invoice_manual, record_billing_event

CREATE OR REPLACE FUNCTION public.record_billing_event(_studio_id UUID, _invoice_id UUID, _event_type TEXT, _gateway_name TEXT DEFAULT NULL, _payload JSONB DEFAULT NULL)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.billing_events(studio_id, invoice_id, event_type, gateway_name, payload)
  VALUES (_studio_id, _invoice_id, _event_type, _gateway_name, _payload);
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_billing_event(UUID, UUID, TEXT, TEXT, JSONB) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_invoice_manual(_studio_id UUID, _amount NUMERIC, _due_date DATE, _created_by UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _invoice_id UUID;
BEGIN
  IF NOT public.is_super_admin(auth.uid()) AND NOT public.is_studio_member(auth.uid(), _studio_id) THEN
    RAISE EXCEPTION 'not authorized to create invoice';
  END IF;
  INSERT INTO public.billing_invoices(studio_id, amount, due_date, status, created_by)
  VALUES (_studio_id, _amount, _due_date, 'pending', _created_by)
  RETURNING id INTO _invoice_id;

  PERFORM public.record_billing_event(_studio_id, _invoice_id, 'invoice_created', NULL, jsonb_build_object('amount', _amount, 'due_date', _due_date));

  RETURN _invoice_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.create_invoice_manual(NUMERIC, DATE) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_invoice_manual(UUID, NUMERIC, DATE, UUID) TO authenticated;
