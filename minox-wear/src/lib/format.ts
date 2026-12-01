export const formatDA = (n: number, locale: string) =>
  `${new Intl.NumberFormat(locale === 'ar' ? 'ar-DZ' : locale === 'fr' ? 'fr-DZ' : 'en-US').format(n)} ${locale === 'ar' ? 'دج' : 'DA'}`;
export const tr = (obj: Record<string, string> | null, locale: string) => obj?.[locale] ?? obj?.en ?? obj?.fr ?? '';
