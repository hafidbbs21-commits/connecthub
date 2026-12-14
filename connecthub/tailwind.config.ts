import type { Config } from "tailwindcss";
export default { darkMode: "class", content: ["./src/**/*.{ts,tsx}"],
 theme: { extend: { colors: {
  ink: "rgb(var(--ink) / <alpha-value>)", paper: "rgb(var(--paper) / <alpha-value>)",
  card: "rgb(var(--card) / <alpha-value>)", line: "rgb(var(--line) / <alpha-value>)",
  lagoon: "rgb(var(--lagoon) / <alpha-value>)", signal: "rgb(var(--signal) / <alpha-value>)" },
  fontFamily: { sans: ["var(--font-body)", "system-ui"], display: ["var(--font-display)", "system-ui"] } } },
} satisfies Config;
