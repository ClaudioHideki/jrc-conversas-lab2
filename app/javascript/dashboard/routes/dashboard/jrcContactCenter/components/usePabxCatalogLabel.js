import { useI18n } from 'vue-i18n';

export function usePabxCatalogLabel() {
  const { t } = useI18n();
  return (key, args = {}) => t(`JRC_CONTACT_CENTER.PABX_CATALOG.${key}`, args);
}
