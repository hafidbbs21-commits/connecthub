"use client";
import { useState } from "react";
import { z } from "zod";
import { supabaseBrowser } from "@/lib/supabase/client";
const schema = z.object({
  full_name: z.string().min(2).max(80),
  username: z.string().regex(/^[a-z0-9_]{3,24}$/, "Username: 3-24 characters, a-z, 0-9 or _"),
  email: z.string().email(), password: z.string().min(8, "Password needs at least 8 characters"),
});
export default function Register() {
  const [msg, setMsg] = useState(""); const [busy, setBusy] = useState(false);
  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault(); setMsg("");
    const parsed = schema.safeParse(Object.fromEntries(new FormData(e.currentTarget)));
    if (!parsed.success) return setMsg(parsed.error.issues[0].message);
    setBusy(true);
    const { email, password, full_name, username } = parsed.data;
    const { error } = await supabaseBrowser().auth.signUp({ email, password,
      options: { data: { full_name, username }, emailRedirectTo: `${location.origin}/auth/callback` } });
    setBusy(false);
    setMsg(error ? error.message : "Check your inbox to verify your email, then sign in.");
  }
  return (
    <main className="mx-auto grid min-h-screen max-w-md content-center gap-4 p-6">
      <h1 className="font-display text-4xl font-bold">Create your ConnectHub account</h1>
      <form onSubmit={onSubmit} className="grid gap-3">
        <input name="full_name" className="input" placeholder="Full name" required />
        <input name="username" className="input" placeholder="Username" required />
        <input name="email" type="email" className="input" placeholder="Email" required />
        <input name="password" type="password" className="input" placeholder="Password" required />
        <button className="btn" disabled={busy}>{busy ? "Creating…" : "Create account"}</button>
      </form>
      {msg && <p role="status" className="text-sm text-signal">{msg}</p>}
      <a href="/login" className="text-sm text-lagoon">Already a member? Sign in</a>
    </main>
  );
}
