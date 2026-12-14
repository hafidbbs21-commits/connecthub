import { supabaseServer } from "@/lib/supabase/server";
import { revalidatePath } from "next/cache";
import { z } from "zod";

async function publish(form: FormData) {
  "use server";
  const body = z.string().trim().min(1).max(5000).parse(form.get("body"));
  const sb = supabaseServer();
  const { data: { user } } = await sb.auth.getUser();
  if (!user) throw new Error("Not signed in");
  const { error } = await sb.from("posts").insert({ body, author_id: user.id }); // RLS re-checks authorship
  if (error) throw new Error(error.message);
  revalidatePath("/feed");
}

export default async function Feed() {
  const sb = supabaseServer();
  const { data: posts, error } = await sb.from("posts")
    .select("id, body, created_at, profiles!posts_author_id_fkey(username, full_name), likes(count), comments(count)")
    .order("created_at", { ascending: false }).limit(20); // RLS returns only posts this user may see
  return (
    <main className="mx-auto max-w-2xl space-y-4 p-4">
      <form action={publish} className="rounded-2xl border border-line bg-card p-4">
        <textarea name="body" className="input min-h-24" placeholder="What's on your mind?" required maxLength={5000} />
        <div className="mt-3 flex justify-end"><button className="btn">Publish</button></div>
      </form>
      {error && <p role="alert" className="text-signal">Couldn't load the feed. Refresh to try again.</p>}
      {posts?.length === 0 && <p className="py-12 text-center opacity-70">Nothing here yet. Publish the first post or add a friend.</p>}
      {posts?.map((p: any) => (
        <article key={p.id} className="rounded-2xl border border-line bg-card p-4">
          <header className="flex items-baseline gap-2">
            <b>{p.profiles?.full_name}</b><span className="text-sm opacity-60">@{p.profiles?.username}</span>
            <time className="ml-auto text-xs opacity-60" dateTime={p.created_at}>{new Date(p.created_at).toLocaleString()}</time>
          </header>
          <p className="mt-2 whitespace-pre-wrap">{p.body}</p>
          <footer className="mt-3 text-sm opacity-70">{p.likes?.[0]?.count ?? 0} likes · {p.comments?.[0]?.count ?? 0} comments</footer>
        </article>
      ))}
    </main>
  );
}
