import { computed } from 'vue';
import { useMapGetter } from './store';

const DEFAULT_MODULES = Object.freeze({
  conversations: true,
  contacts: true,
  reports: true,
  campaigns: true,
  companies: true,
  captain: true,
  portals: true,
  settings: true,
});

const validLogoUrl = value => {
  if (typeof value !== 'string') return null;
  try {
    const url = new URL(value);
    return url.protocol === 'https:' ? url.toString() : null;
  } catch {
    return null;
  }
};

export const normalizeAccountBranding = account => {
  const raw = account?.custom_attributes?.qivu_brand;
  if (!raw || typeof raw !== 'object') return null;

  const primaryColor = /^#[0-9a-f]{6}$/i.test(raw.primary_color ?? '')
    ? raw.primary_color.toUpperCase()
    : null;

  return {
    name:
      typeof raw.name === 'string' && raw.name.trim()
        ? raw.name.trim()
        : account?.name,
    logoUrl: validLogoUrl(raw.logo_url),
    primaryColor,
    crmMode: raw.crm_mode === 'embedded' ? 'embedded' : null,
    modules: Object.fromEntries(
      Object.entries(DEFAULT_MODULES).map(([key, fallback]) => [
        key,
        typeof raw.modules?.[key] === 'boolean' ? raw.modules[key] : fallback,
      ])
    ),
  };
};

export const hexToRgbChannels = value => {
  if (!/^#[0-9a-f]{6}$/i.test(value ?? '')) return null;
  return [1, 3, 5]
    .map(offset => Number.parseInt(value.slice(offset, offset + 2), 16))
    .join(' ');
};

export function useAccountBranding() {
  const accountId = useMapGetter('getCurrentAccountId');
  const getAccount = useMapGetter('accounts/getAccount');
  const globalConfig = useMapGetter('globalConfig/get');

  const account = computed(() => getAccount.value(accountId.value));
  const branding = computed(() => normalizeAccountBranding(account.value));
  const logoUrl = computed(
    () => branding.value?.logoUrl || globalConfig.value.logoThumbnail
  );
  const primaryColor = computed(() => branding.value?.primaryColor ?? null);
  const isModuleEnabled = moduleName =>
    branding.value?.modules?.[moduleName] ?? true;

  return { account, branding, logoUrl, primaryColor, isModuleEnabled };
}
