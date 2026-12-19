<script setup>
import { isControlDeskView } from 'dashboard/routes/dashboard/jrcContactCenter/controlDeskView';
import { computed } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useAccount } from 'dashboard/composables/useAccount';
import { useKbd } from 'dashboard/composables/utils/useKbd';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { initializeAudioAlerts } from 'dashboard/helper/scriptHelpers';
import SoftphoneDownload from './SoftphoneDownload.vue';
import VoicePresenceControl from './VoicePresenceControl.vue';

import Avatar from 'next/avatar/Avatar.vue';
import SidebarNotificationBell from 'dashboard/components-next/sidebar/SidebarNotificationBell.vue';
import SidebarProfileMenuStatus from 'dashboard/components-next/sidebar/SidebarProfileMenuStatus.vue';
import { DropdownContainer, DropdownBody } from 'next/dropdown-menu/base';

const { t } = useI18n();
const route = useRoute();
const onDesk = computed(() => isControlDeskView(route));
const { accountId, accountScopedRoute } = useAccount();
const searchShortcut = useKbd([`$mod`, 'k']);
const SEARCH_PLACEHOLDER = 'Pesquisar conversas, contatos ou mensagens...';

const currentUser = useMapGetter('getCurrentUser');
const currentUserId = useMapGetter('getCurrentUserID');
const currentUserAvailability = useMapGetter('getCurrentUserAvailability');
const { uiSettings, updateUISettings } = useUISettings();
const soundEnabled = computed(
  () =>
    !(uiSettings.value.enable_audio_alerts || 'all').split('+').includes('none')
);
const soundLabel = computed(() =>
  soundEnabled.value
    ? t('SIDEBAR.MUTE_MESSAGE_SOUND')
    : t('SIDEBAR.UNMUTE_MESSAGE_SOUND')
);

const toggleMessageSound = () => {
  const settings = soundEnabled.value
    ? {
        enable_audio_alerts: 'none',
        last_enabled_audio_alerts:
          uiSettings.value.enable_audio_alerts || 'all',
      }
    : {
        enable_audio_alerts:
          uiSettings.value.last_enabled_audio_alerts || 'all',
      };
  initializeAudioAlerts({
    ...currentUser.value,
    ui_settings: { ...uiSettings.value, ...settings },
  });
  updateUISettings(settings);
};

const availability = computed(() => {
  const statuses = {
    online: { label: 'Disponível', color: 'bg-n-teal-9' },
    offline: { label: 'Indisponível', color: 'bg-n-slate-9' },
    meeting: { label: 'Reunião', color: 'bg-n-blue-9' },
    feedback: { label: 'Feedback', color: 'bg-n-violet-9' },
    end_shift: { label: 'Fim do turno', color: 'bg-n-gray-9' },
    training: { label: 'Treinamento', color: 'bg-n-purple-9' },
    bathroom_break: { label: 'Pausa banheiro', color: 'bg-n-cyan-9' },
    lunch_break: { label: 'Pausa almoço', color: 'bg-n-amber-9' },
    manual_call: { label: 'Chamada Manual', color: 'bg-n-rose-9' },
  };

  return statuses[currentUserAvailability.value] || statuses.offline;
});
</script>

<template>
  <header
    :class="
      onDesk &&
      'bg-gradient-to-r from-[#e4eeff] via-[#94bafa] to-[#0a4fd2] dark:from-[#091b47] dark:via-[#133475] dark:to-[#194792] !px-4 !gap-3'
    "
    class="hidden md:flex h-[78px] flex-shrink-0 items-center justify-between gap-3 border-b border-n-weak bg-n-solid-1 px-4 xl:gap-8 xl:px-7"
  >
    <div v-if="onDesk" class="flex min-w-0 flex-1 items-center gap-3">
      <span
        class="hidden lg:grid size-12 xl:size-14 shrink-0 place-items-center rounded-2xl bg-gradient-to-br from-[#078aff] via-[#0557f8] to-[#0020be] text-white shadow-lg shadow-blue-700/30"
      >
        <span class="i-lucide-settings size-7" />
      </span>
      <div class="min-w-0 text-[#041546] dark:text-white">
        <div
          class="truncate text-base lg:text-2xl font-extrabold tracking-tight xl:text-3xl"
        >
          {{ t('JRC_CONTACT_CENTER.NAV.CONTROL_DESK') }}
        </div>
        <div
          class="hidden truncate text-sm font-semibold text-[#093599] dark:text-blue-100 lg:block"
        >
          {{ t('JRC_CONTACT_CENTER.DESK_HOME.SUBTITLE') }}
        </div>
      </div>
    </div>
    <div
      v-if="onDesk"
      id="jrc-desk-provider"
      class="hidden empty:!hidden 2xl:block"
    />
    <RouterLink
      :to="{ name: 'search' }"
      :class="onDesk && '!size-10 !shrink-0 !justify-center !p-0 !rounded-full'"
      :aria-label="SEARCH_PLACEHOLDER"
      :title="SEARCH_PLACEHOLDER"
      class="group flex h-12 min-w-0 w-full max-w-3xl items-center gap-3 rounded-xl border border-n-weak bg-n-surface-1 px-4 shadow-sm transition hover:border-n-blue-7 hover:shadow"
    >
      <span
        class="i-lucide-search size-5 flex-shrink-0 text-n-slate-10 group-hover:text-n-brand"
      />
      <span v-if="!onDesk" class="flex-1 truncate text-sm text-n-slate-10">
        {{ SEARCH_PLACEHOLDER }}
      </span>
      <kbd
        v-if="!onDesk"
        class="hidden rounded-md border border-n-weak bg-n-solid-2 px-2 py-0.5 text-xs text-n-slate-10 xl:block"
      >
        {{ searchShortcut }}
      </kbd>
    </RouterLink>

    <div
      class="flex flex-shrink-0 items-center gap-3"
      :class="
        onDesk &&
        'rounded-2xl bg-n-solid-1/95 px-2 py-1 shadow-sm max-xl:!gap-1'
      "
    >
      <VoicePresenceControl
        :account-id="Number(accountId)"
        :user-id="Number(currentUserId)"
      >
        <DropdownContainer>
          <template #trigger="{ toggle, isOpen }">
            <button
              type="button"
              class="flex h-10 items-center gap-2 rounded-full border border-n-weak bg-n-surface-1 px-4 text-sm font-medium text-n-slate-12 transition hover:bg-n-alpha-1"
              :class="{ 'bg-n-alpha-1': isOpen }"
              @click="toggle"
            >
              <span class="size-2.5 rounded-full" :class="availability.color" />
              <span>{{ availability.label }}</span>
              <span class="i-lucide-chevron-down size-4 text-n-slate-10" />
            </button>
          </template>
          <DropdownBody class="z-50 mt-2 min-w-80 ltr:right-0 rtl:left-0">
            <SidebarProfileMenuStatus />
          </DropdownBody>
        </DropdownContainer>
      </VoicePresenceControl>

      <button
        type="button"
        class="grid size-10 flex-shrink-0 place-items-center rounded-full border border-n-weak text-n-slate-11 transition hover:bg-n-alpha-1 hover:text-n-brand"
        :aria-pressed="soundEnabled"
        :aria-label="soundLabel"
        :title="soundLabel"
        @click="toggleMessageSound"
      >
        <span
          class="size-5"
          :class="soundEnabled ? 'i-lucide-volume-2' : 'i-lucide-volume-x'"
          aria-hidden="true"
        />
      </button>

      <SoftphoneDownload />

      <SidebarNotificationBell
        class="!size-10 !rounded-full !border !border-n-weak hover:!bg-n-alpha-1"
        @open-notification-panel="
          $router.push(accountScopedRoute('notifications_index'))
        "
      />

      <RouterLink
        :to="
          accountScopedRoute('portals_index', {
            navigationPath: 'portals_articles_index',
          })
        "
        class="grid size-10 place-items-center rounded-full text-n-slate-11 transition hover:bg-n-alpha-1 hover:text-n-brand"
        :title="t('SIDEBAR.HELP_CENTER.TITLE')"
      >
        <span class="i-lucide-circle-help size-5" />
      </RouterLink>

      <RouterLink
        :to="accountScopedRoute('profile_settings_index')"
        class="rounded-full outline outline-2 outline-transparent transition hover:outline-n-brand/30"
        :title="t('SIDEBAR.PROFILE_SETTINGS')"
      >
        <Avatar
          :size="40"
          :name="currentUser.available_name"
          :src="currentUser.avatar_url"
        />
      </RouterLink>
    </div>
  </header>
</template>
