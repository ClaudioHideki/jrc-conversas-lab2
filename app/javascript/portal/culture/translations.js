import { useI18n } from 'vue-i18n';
import messages from './pt_BR.json';

export function useCultureTranslations() {
  return useI18n({
    useScope: 'local',
    inheritLocale: false,
    locale: 'pt_BR',
    messages: { pt_BR: messages },
  });
}
