"use client";
import { useState } from "react";
import { supabaseBrowser } from "@/lib/supabase/client";
export default function Login() {
  const [msg, setMsg] = useState("");
  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const { error } = await supabaseBrowser().auth.signInWithPassword({ email: String(f.get("email")), password: String(f.get("password")) });
    if (error) setMsg(error.message); else location.href = "/feed";
  }
  async function reset(email: string) {
    if (!email) return setMsg("Enter your email first.");
    const { error } = await supabaseBrowser().auth.resetPasswordForEmail(email, { redirectTo: `${location.origin}/auth/callback?next=/feed` });
    setMsg(error ? error.message : "Password reset link sent.");
  }
  return (
    <main className="mx-auto grid min-h-screen max-w-md content-center gap-4 p-6">
      <h1 className="font-display text-4xl font-bold">Welcome back</h1>
      <form onSubmit={onSubmit} className="grid gap-3">
        <input id="email" name="email" type="email" className="input" placeholder="Email" required />
        <input name="password" type="password" className="input" placeholder="Password" required />
        <button className="btn">Sign in</button>
      </form>
      <button type="button" className="text-left text-sm text-lagoon"
        onClick={() => reset((document.getElementById("email") as HTMLInputElement).value)}>Forgot password?</button>
      {msg && <p role="status" className="text-sm text-signal">{msg}</p>}
      <a href="/register" className="text-sm text-lagoon">New here? Create an account</a>
    </main>
  );
}
