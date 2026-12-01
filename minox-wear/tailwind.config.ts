import type { Config } from 'tailwindcss';
export default {
  content: ['./src/**/*.{ts,tsx}'],
  theme: { extend: { colors: { ink: '#0a0a0a', charcoal: '#1c1c1e', stone: '#8a8a8e', bone: '#f5f5f3' } } },
  plugins: [],
} satisfies Config;
