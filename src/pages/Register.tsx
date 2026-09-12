import { useState, useEffect } from "react";
import { Link, useNavigate } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { useAuth } from "@/lib/auth-context";
import { sanitizeText, isValidEmail, normalizePhoneBR } from "@/lib/utils";
import { toast } from "sonner";

export default function Register() {
  const nav = useNavigate();
  const { user, loading } = useAuth();
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => { if (!loading && user) nav("/onboarding", { replace: true }); }, [user, loading, nav]);

  const onSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (password.length < 8) { toast.error("Senha deve ter ao menos 8 caracteres"); return; }
    const emailNorm = String(email).trim().toLowerCase();
    if (!isValidEmail(emailNorm)) { toast.error("Email inválido"); return; }
    const phoneNorm = normalizePhoneBR(phone);
    if (phone && !phoneNorm) { toast.error("Telefone inválido (DD+Número)"); return; }
    setBusy(true);
    const { error } = await supabase.auth.signUp({
      email: emailNorm, password,
      options: {
        emailRedirectTo: `${window.location.origin}/onboarding`,
        data: { full_name: sanitizeText(fullName).slice(0, 255) || fullName.trim(), phone: phoneNorm },
      },
    });
    setBusy(false);
    if (error) { toast.error(error.message); return; }
    toast.success("Conta criada! Vamos configurar seu estúdio.");
    nav("/onboarding", { replace: true });
  };

  return (
    <div className="flex min-h-screen items-center justify-center p-4" style={{ background: "var(--gradient-hero), hsl(var(--background))" }}>
      <Card className="w-full max-w-md border-border/60">
        <CardHeader>
          <CardTitle>Criar sua conta</CardTitle>
          <CardDescription>O próximo passo será configurar seu estúdio.</CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={onSubmit} className="space-y-4">
            <div className="space-y-2">
              <Label htmlFor="name">Nome completo</Label>
              <Input id="name" required value={fullName} onChange={e => setFullName(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="email">Email</Label>
              <Input id="email" type="email" required value={email} onChange={e => setEmail(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="phone">Telefone</Label>
              <Input id="phone" value={phone} onChange={e => setPhone(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="password">Senha (mín. 8)</Label>
              <Input id="password" type="password" required minLength={8} value={password} onChange={e => setPassword(e.target.value)} />
            </div>
            <Button type="submit" className="w-full" disabled={busy}>{busy ? "Criando..." : "Criar conta"}</Button>
            <p className="text-sm text-muted-foreground text-center">
              Já tem conta? <Link to="/login" className="text-primary hover:underline">Entrar</Link>
            </p>
          </form>
        </CardContent>
      </Card>
    </div>
  );
}
