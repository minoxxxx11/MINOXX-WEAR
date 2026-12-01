import createMiddleware from 'next-intl/middleware';
import { locales, defaultLocale } from './i18n';
// localeDetection + cookie remember the visitor's chosen language.
export default createMiddleware({ locales, defaultLocale, localePrefix: 'always' });
export const config = { matcher: ['/((?!api|_next|_vercel|.*\\..*).*)'] };
