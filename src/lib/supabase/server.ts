import { createServerClient, type SetAllCookies } from "@supabase/ssr";
import { cookies } from "next/headers";

export function supabaseServer() {
  const store = cookies();

  const setAll: SetAllCookies = (list) => {
    try {
      list.forEach(({ name, value, options }) => store.set(name, value, options));
    } catch {
      // Called from a Server Component: cookies are read-only there.
      // Safe to ignore because the middleware refreshes the session.
    }
  };

  return createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, {
    cookies: { getAll: () => store.getAll(), setAll },
  });
}
