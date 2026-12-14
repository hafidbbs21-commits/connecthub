import { createServerClient, type CookieOptions } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";
export async function middleware(req: NextRequest) {
  const res = NextResponse.next({ request: req });
  const sb = createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, {
    cookies: { getAll: () => req.cookies.getAll(),
      setAll: (l: { name: string; value: string; options: CookieOptions }[]) => { l.forEach(({ name, value, options }) => res.cookies.set(name, value, options)); } } });
  const { data: { user } } = await sb.auth.getUser();
  const p = req.nextUrl.pathname;
  const open = p.startsWith("/login") || p.startsWith("/register") || p.startsWith("/auth");
  if (!user && !open) return NextResponse.redirect(new URL("/login", req.url));
  if (user && !p.startsWith("/auth") && open) return NextResponse.redirect(new URL("/feed", req.url));
  return res;
}
export const config = { matcher: ["/((?!_next|favicon.ico).*)"] };
