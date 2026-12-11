/**
 * U4-A content sets the panel can publish (functions/src/admin/content.ts validates them again
 * and is the authority). Each payload overrides the app's bundled data by key, so it only needs
 * the entries to add or correct.
 */
export type ContentName = 'airline_baggage' | 'arrival_guide';

export const CONTENT_SETS: Array<{ name: ContentName; label: string; hint: string; example: unknown }> = [
  {
    name: 'airline_baggage',
    label: 'Havayolu bagaj kuralları',
    hint: 'Aynı IATA koduna sahip gömülü kuralın yerine geçer; yeni kodlar listeye eklenir. Ağırlıklar kg.',
    example: {
      airlines: [{
        iataCode: 'TK', airlineName: 'Turkish Airlines', countryFlag: '🇹🇷', cabinLimitKg: 8, cabinDimensions: '55 x 40 x 23 cm',
        personalItemLimitKg: 4, personalItemDimensions: '40 x 30 x 15 cm', checkedLimitKg: 23, notes: '',
        packages: [{ id: 'TK_ECOFLY', name: 'EcoFly', cabinLimitKg: 8, cabinDimensions: '55 x 40 x 23 cm', checkedLimitKg: 20, description: '' }],
      }],
    },
  },
  {
    name: 'arrival_guide',
    label: 'Varış rehberi (ülke bilgileri)',
    hint: 'Ülke kodu (ISO, büyük harf) başına bahşiş aralığı ve toplu taşıma kartı; gömülü ülke verisinin yerine geçer.',
    example: { countries: { TR: { tip: '5–10%', transit: 'İstanbulkart' } } },
  },
];

/** Parses the editor text; `error` is a Turkish message for the first problem found. */
export function parseContent(name: ContentName, text: string): { data?: unknown; error?: string } {
  let data: unknown;
  try {
    data = JSON.parse(text);
  } catch (err) {
    return { error: `Geçersiz JSON: ${(err as Error).message}` };
  }
  const root = data as Record<string, unknown> | null;
  if (!root || typeof root !== 'object' || Array.isArray(root)) return { error: 'Kök değer bir nesne olmalı.' };
  if (name === 'airline_baggage') {
    if (!Array.isArray(root.airlines) || root.airlines.length === 0) return { error: '"airlines" boş olmayan bir dizi olmalı.' };
    const seen = new Set<string>();
    for (const [i, a] of root.airlines.entries()) {
      const code = String((a as Record<string, unknown>)?.iataCode ?? '').trim().toUpperCase();
      if (!/^[A-Z0-9]{2,3}$/.test(code)) return { error: `${i + 1}. kayıt: geçersiz IATA kodu.` };
      if (seen.has(code)) return { error: `${code} iki kez var.` };
      seen.add(code);
    }
  } else {
    const countries = root.countries as Record<string, unknown> | undefined;
    if (!countries || typeof countries !== 'object' || Array.isArray(countries) || Object.keys(countries).length === 0) {
      return { error: '"countries" boş olmayan bir nesne olmalı.' };
    }
    const bad = Object.keys(countries).find((k) => !/^[A-Z]{2}$/.test(k));
    if (bad) return { error: `"${bad}": ülke kodu iki büyük harf olmalı (ör. TR).` };
  }
  return { data };
}
