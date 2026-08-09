import { describe, expect, it } from 'vitest';
import {
  hexToRgbChannels,
  normalizeAccountBranding,
} from '../useAccountBranding';

describe('account white label', () => {
  it('normalizes branding and module policy from qivu_brand', () => {
    const branding = normalizeAccountBranding({
      name: 'Fallback',
      custom_attributes: {
        qivu_brand: {
          name: 'Parceiro Um',
          logo_url: 'https://cdn.example.com/logo.png',
          primary_color: '#7c3aed',
          crm_mode: 'embedded',
          modules: { reports: false, settings: false },
        },
      },
    });

    expect(branding).toMatchObject({
      name: 'Parceiro Um',
      logoUrl: 'https://cdn.example.com/logo.png',
      primaryColor: '#7C3AED',
      crmMode: 'embedded',
      modules: { conversations: true, reports: false, settings: false },
    });
    expect(hexToRgbChannels(branding.primaryColor)).toBe('124 58 237');
  });

  it('rejects unsafe logo and invalid color', () => {
    const branding = normalizeAccountBranding({
      name: 'Parceiro',
      custom_attributes: {
        qivu_brand: {
          logo_url: 'http://cdn.example.com/insecure.png',
          primary_color: 'red',
        },
      },
    });

    expect(branding.logoUrl).toBeNull();
    expect(branding.primaryColor).toBeNull();
  });

  it('returns null before an account-scoped brand is loaded', () => {
    expect(normalizeAccountBranding({ name: 'Qivu' })).toBeNull();
  });
});
