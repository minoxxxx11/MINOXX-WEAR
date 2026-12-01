import { getTranslations } from 'next-intl/server';
import { supabaseServer } from '@/lib/supabase/server';
import { formatDA, tr } from '@/lib/format';

export const revalidate = 30; // admin changes show on the public site within seconds

export default async function Home({ params: { locale } }: { params: { locale: string } }) {
  const t = await getTranslations('home');
  const { data: products } = await supabaseServer()
    .from('products').select('id,slug,name,price,images').eq('active', true).order('created_at', { ascending: false }).limit(8);
  return (
    <section className="px-5 py-10">
      <h2 className="mb-6 text-2xl font-semibold">{t('newArrivals')}</h2>
      {!products?.length ? <p className="text-stone">{t('empty')}</p> : (
        <div className="grid grid-cols-2 gap-4 md:grid-cols-4">
          {products.map((p) => (
            <a key={p.id} href={`/${locale}/product/${p.slug}`}>
              <div className="aspect-[3/4] bg-charcoal/5" style={{ backgroundImage: `url(${p.images?.[0] ?? ''})`, backgroundSize: 'cover' }} />
              <p className="mt-2 text-sm">{tr(p.name, locale)}</p>
              <p className="text-sm text-stone">{formatDA(p.price, locale)}</p>
            </a>
          ))}
        </div>
      )}
    </section>
  );
}
