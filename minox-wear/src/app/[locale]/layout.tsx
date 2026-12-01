import '../globals.css';
import Link from 'next/link';
import { NextIntlClientProvider } from 'next-intl';
import { getMessages, getTranslations } from 'next-intl/server';
import { locales } from '@/i18n';

export const generateStaticParams = () => locales.map((locale) => ({ locale }));

export default async function RootLayout({ children, params: { locale } }: { children: React.ReactNode; params: { locale: string } }) {
  const messages = await getMessages();
  const t = await getTranslations('nav');
  return (
    <html lang={locale} dir={locale === 'ar' ? 'rtl' : 'ltr'}>
      <body>
        <NextIntlClientProvider messages={messages}>
          <header className="sticky top-0 z-40 flex items-center justify-between border-b border-black/10 bg-bone/90 px-5 py-4 backdrop-blur">
            <Link href={`/${locale}`} className="text-lg font-semibold tracking-[0.2em]">MINOX.WEAR</Link>
            <nav className="flex items-center gap-5 text-sm">
              <Link href={`/${locale}/shop`}>{t('shop')}</Link>
              <Link href={`/${locale}/contact`}>{t('contact')}</Link>
              <span className="flex gap-2 text-xs uppercase text-stone">
                {locales.map((l) => <Link key={l} href={`/${l}`} className={l === locale ? 'text-ink' : ''}>{l}</Link>)}
              </span>
            </nav>
          </header>
          <main>{children}</main>
        </NextIntlClientProvider>
      </body>
    </html>
  );
}
