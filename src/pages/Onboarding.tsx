import { useState, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Textarea } from "@/components/ui/textarea";
import { useTenant } from "@/lib/tenant-context";
import { toast } from "sonner";

export default function Onboarding() {
  const nav = useNavigate();
  const { studios, loading, refresh } = useTenant();
  const [name, setName] = useState("");
  const [cnpj, setCnpj] = useState("");
  const [phone, setPhone] = useState("");
  const [email, setEmail] = useState("");
  const [city, setCity] = useState("");
  const [stateUf, setStateUf] = useState("");
  const [address, setAddress] = useState("");
  const [busy, setBusy] = useState(false);

  // If user already belongs to at least one studio, skip onboarding
  useEffect(() => {
    if (!loading && studios.length > 0) nav("/dashboard", { replace: true });
  }, [loading, studios, nav]);

  const onSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (name.trim().length < 2) { toast.error("Nome do estúdio é obrigatório"); return; }
    setBusy(true);
    const slug = name.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
      .replace(/[^a-z0-9]+/g, "-").replace(/(^-|-$)/g, "");
    const { data, error } = await supabase.rpc("create_studio_workspace_with_subscription", {
      _name: name, _slug: slug, _cnpj: cnpj || null, _phone: phone || null,
      _email: email || null, _address: address || null, _city: city || null, _state: stateUf || null,
    });
    setBusy(false);
    if (error) { toast.error(error.message); return; }
    toast.success("Estúdio criado!");
    await refresh();
    nav("/dashboard", { replace: true });
  };

  return (
    <div className="flex min-h-screen items-center justify-center p-4" style={{ background: "var(--gradient-hero), hsl(var(--background))" }}>
      <Card className="w-full max-w-2xl border-border/60">
        <CardHeader>
          <CardTitle>Configure seu estúdio</CardTitle>
          <CardDescription>Esses dados criam seu workspace isolado. Você poderá editar depois.</CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={onSubmit} className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div className="space-y-2 md:col-span-2">
              <Label htmlFor="name">Nome do estúdio *</Label>
              <Input id="name" required value={name} onChange={e => setName(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="cnpj">CNPJ (opcional)</Label>
              <Input id="cnpj" value={cnpj} onChange={e => setCnpj(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="phone">Telefone</Label>
              <Input id="phone" value={phone} onChange={e => setPhone(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="cemail">Email comercial</Label>
              <Input id="cemail" type="email" value={email} onChange={e => setEmail(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="city">Cidade</Label>
              <Input id="city" value={city} onChange={e => setCity(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="state">UF</Label>
              <Input id="state" maxLength={2} value={stateUf} onChange={e => setStateUf(e.target.value.toUpperCase())} />
            </div>
            <div className="space-y-2 md:col-span-2">
              <Label htmlFor="address">Endereço</Label>
              <Textarea id="address" value={address} onChange={e => setAddress(e.target.value)} />
            </div>
            <div className="md:col-span-2">
              <Button type="submit" disabled={busy} className="w-full">
                {busy ? "Criando workspace..." : "Criar estúdio e entrar"}
              </Button>
            </div>
          </form>
        </CardContent>
      </Card>
    </div>
  );
}
