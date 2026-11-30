declare const __CAC_VERSION__: string | undefined;

/**
 * Current unmbt/cac package version, automatically synced from the repository's
 * root `moon.mod` at build/dev time via Vite `define`.
 */
export const CAC_VERSION: string =
  typeof __CAC_VERSION__ === 'string' && __CAC_VERSION__.length > 0
    ? __CAC_VERSION__
    : '0.1.1';
