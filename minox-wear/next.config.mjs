import createNextIntlPlugin from 'next-intl/plugin';
const withNextIntl = createNextIntlPlugin('./src/i18n.ts');
export default withNextIntl({
  images: { remotePatterns: [{ protocol: 'https', hostname: '*.supabase.co' }] },
});
