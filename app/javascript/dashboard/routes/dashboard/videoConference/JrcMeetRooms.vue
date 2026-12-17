<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import videoConferenceMessages from 'dashboard/i18n/locale/en/videoConference.json';
import JrcMeetingsAPI from 'dashboard/api/jrcMeetings';

const props = defineProps({
  accountId: { type: String, required: true },
});

const { t } = useI18n({
  useScope: 'local',
  fallbackLocale: 'en',
  messages: { en: videoConferenceMessages },
});
const rooms = ref([]);
const roomName = ref('');
const requirePin = ref(true);
const pin = ref('');
const editing = ref(null);
const removing = ref(null);
const nameField = ref(null);
const loading = ref(true);
const creating = ref(false);
const starting = ref(null);
const error = ref('');
const loadFailed = ref(false);
const copied = ref(null);
let pendingCreation;

const showError = (failure, fallback) => {
  const code = failure?.response?.data?.code;
  const messages = {
    LIVE_SESSION_EXISTS: t('VIDEO_CONFERENCE.MEET.BUSY'),
    ROOM_QUOTA: t('VIDEO_CONFERENCE.MEET.QUOTA'),
    CONCURRENT_SESSION_QUOTA: t('VIDEO_CONFERENCE.MEET.CAPACITY'),
    SESSION_RECONCILING: t('VIDEO_CONFERENCE.MEET.PREPARING'),
  };
  error.value = messages[code] || fallback;
};

const loadRooms = async () => {
  loading.value = true;
  loadFailed.value = false;
  error.value = '';
  try {
    const { data } = await JrcMeetingsAPI.list(props.accountId);
    rooms.value = data.items;
  } catch (failure) {
    loadFailed.value = true;
    showError(failure, t('VIDEO_CONFERENCE.MEET.LOAD_ERROR'));
  } finally {
    loading.value = false;
  }
};

const setEditor = room => {
  editing.value = room;
  removing.value = null;
  roomName.value = room?.room_name ?? '';
  requirePin.value = room?.code_required ?? true;
  pin.value = '';
  error.value = '';
  pendingCreation = null;
  if (room) nameField.value?.focus();
};

const removeRoom = async room => {
  if (creating.value || removing.value !== room.meeting_id) return;
  creating.value = true;
  error.value = '';
  try {
    await JrcMeetingsAPI.removeRoom(props.accountId, room.meeting_id);
    rooms.value = rooms.value.filter(
      item => item.meeting_id !== room.meeting_id
    );
    if (editing.value?.meeting_id === room.meeting_id) setEditor(null);
    removing.value = null;
  } catch (failure) {
    showError(failure, t('VIDEO_CONFERENCE.MEET.CHANGE_ERROR'));
  } finally {
    creating.value = false;
  }
};

const saveRoom = async () => {
  if (creating.value) return;
  creating.value = true;
  error.value = '';
  const fields = {
    room_name: roomName.value.trim(),
    access_code: requirePin.value ? pin.value : '',
  };
  if (editing.value) {
    const id = editing.value.meeting_id;
    if (requirePin.value && !pin.value && editing.value.code_required) {
      delete fields.access_code;
    }
    try {
      const { data } = await JrcMeetingsAPI.updateRoom(
        props.accountId,
        id,
        fields
      );
      rooms.value = rooms.value.map(room =>
        room.meeting_id === id ? { ...room, ...data } : room
      );
      setEditor(null);
    } catch (failure) {
      showError(failure, t('VIDEO_CONFERENCE.MEET.CHANGE_ERROR'));
    } finally {
      creating.value = false;
    }
    return;
  }
  const fingerprint = JSON.stringify(fields);
  if (pendingCreation?.fingerprint !== fingerprint) {
    pendingCreation = { fingerprint, id: crypto.randomUUID() };
  }

  try {
    const { data } = await JrcMeetingsAPI.createMeeting(props.accountId, {
      ...fields,
      allow_guest_start: true,
      request_id: pendingCreation.id,
    });
    rooms.value = [
      data,
      ...rooms.value.filter(room => room.meeting_id !== data.meeting_id),
    ];
    pendingCreation = null;
    roomName.value = '';
    pin.value = '';
  } catch (failure) {
    showError(failure, t('VIDEO_CONFERENCE.MEET.CREATE_ERROR'));
  } finally {
    creating.value = false;
  }
};

const copyInvite = async room => {
  copied.value = null;
  error.value = '';
  try {
    await navigator.clipboard.writeText(room.guest_url);
    copied.value = room.meeting_id;
  } catch {
    error.value = t('VIDEO_CONFERENCE.MEET.COPY_ERROR');
  }
};

const enterRoom = async room => {
  if (starting.value) return;
  error.value = '';
  const tab = window.open('', '_blank');
  if (!tab) {
    error.value = t('VIDEO_CONFERENCE.MEET.TAB_BLOCKED');
    return;
  }

  tab.opener = null;
  starting.value = room.meeting_id;
  try {
    const { data } = await JrcMeetingsAPI.start(
      props.accountId,
      room.meeting_id
    );
    const destination = new URL(data.moderator_url);
    if (
      destination.protocol !== 'https:' ||
      destination.pathname !== '/engine/'
    ) {
      throw new Error('Invalid meeting destination');
    }

    tab.location.replace(destination.href);
  } catch (failure) {
    tab.close();
    showError(failure, t('VIDEO_CONFERENCE.MEET.START_ERROR'));
  } finally {
    starting.value = null;
  }
};

onMounted(loadRooms);
</script>

<template>
  <section
    class="mt-5 grid items-start gap-4 lg:grid-cols-[minmax(280px,360px)_1fr]"
  >
    <form
      class="space-y-4 rounded-2xl border border-n-weak bg-n-solid-2 p-5"
      @submit.prevent="saveRoom"
    >
      <h2 class="text-lg font-semibold text-n-slate-12">
        {{
          editing
            ? t('VIDEO_CONFERENCE.MEET.EDIT_TITLE')
            : t('VIDEO_CONFERENCE.MEET.CREATE')
        }}
      </h2>
      <label class="block space-y-1">
        <span>{{ t('VIDEO_CONFERENCE.MEET.ROOM_NAME') }}</span>
        <input
          ref="nameField"
          v-model="roomName"
          autocomplete="off"
          required
          minlength="2"
          maxlength="120"
          :disabled="creating"
          data-testid="meet-room-name"
          class="w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
        />
      </label>
      <label class="block space-y-1">
        <input
          v-model="requirePin"
          type="checkbox"
          data-testid="meet-require-pin"
          :disabled="creating"
          @change="pin = ''"
        />
        <span class="ms-2">{{ t('VIDEO_CONFERENCE.MEET.REQUIRE_PIN') }}</span>
      </label>
      <p v-if="!requirePin" class="text-sm text-n-slate-11">
        {{ t('VIDEO_CONFERENCE.MEET.NO_PIN_HELP') }}
      </p>
      <label v-else class="block space-y-1">
        <span>{{
          editing?.code_required
            ? t('VIDEO_CONFERENCE.MEET.KEEP')
            : t('VIDEO_CONFERENCE.MEET.PIN')
        }}</span>
        <input
          v-model="pin"
          :required="!editing?.code_required"
          type="password"
          inputmode="numeric"
          autocomplete="new-password"
          pattern="[0-9]{4,12}"
          minlength="4"
          maxlength="12"
          :disabled="creating"
          data-testid="meet-room-pin"
          class="w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
        />
      </label>
      <p class="text-sm text-n-slate-11">
        {{ t('VIDEO_CONFERENCE.MEET.HELP') }}
      </p>
      <p
        v-if="editing && !editing.allow_guest_start"
        class="text-sm text-n-amber-11"
      >
        {{ t('VIDEO_CONFERENCE.MEET.LEGACY') }}
      </p>
      <button
        type="submit"
        :disabled="creating || loading"
        class="rounded-xl bg-n-blue-9 px-4 py-2 font-semibold text-white hover:bg-n-blue-10 disabled:opacity-50"
      >
        {{
          creating
            ? t('VIDEO_CONFERENCE.MEET.SAVING')
            : editing
              ? t('VIDEO_CONFERENCE.MEET.SAVE')
              : t('VIDEO_CONFERENCE.MEET.CREATE')
        }}
      </button>
      <button
        v-if="editing"
        type="button"
        :disabled="creating"
        class="ms-3 text-sm"
        @click="setEditor(null)"
      >
        {{ t('VIDEO_CONFERENCE.MEET.CANCEL') }}
      </button>
    </form>
    <div class="rounded-2xl border border-n-weak bg-n-solid-2 p-5">
      <h2 class="mb-4 text-lg font-semibold text-n-slate-12">
        {{ t('VIDEO_CONFERENCE.MEET.MY_ROOMS') }}
      </h2>
      <p v-if="error" role="alert" class="mb-3 text-n-amber-11">
        {{ error }}
      </p>
      <button
        v-if="loadFailed"
        type="button"
        class="mb-3 text-n-blue-11 underline"
        @click="loadRooms"
      >
        {{ t('VIDEO_CONFERENCE.MEET.RETRY') }}
      </button>
      <p v-if="loading" role="status">
        {{ t('VIDEO_CONFERENCE.MEET.LOADING') }}
      </p>
      <p v-else-if="!rooms.length && !error">
        {{ t('VIDEO_CONFERENCE.MEET.EMPTY') }}
      </p>
      <ul v-else class="list-none divide-y divide-n-weak">
        <li v-for="room in rooms" :key="room.meeting_id" class="space-y-2 py-3">
          <h3 class="break-words font-semibold text-n-slate-12">
            {{ room.room_name }}
          </h3>
          <p class="text-sm text-n-slate-11">
            {{
              room.code_required
                ? t('VIDEO_CONFERENCE.MEET.WITH_PIN')
                : t('VIDEO_CONFERENCE.MEET.WITHOUT_PIN')
            }}
          </p>
          <div
            v-if="removing === room.meeting_id"
            class="space-y-3 rounded-lg bg-n-solid-1 p-3"
            role="alert"
          >
            <p>
              {{ t('VIDEO_CONFERENCE.MEET.WARNING', { name: room.room_name }) }}
            </p>
            <button
              type="button"
              :disabled="creating"
              data-testid="confirm-remove"
              class="rounded-lg bg-n-ruby-9 px-3 py-2 text-white"
              @click="removeRoom(room)"
            >
              {{ t('VIDEO_CONFERENCE.MEET.CONFIRM') }}
            </button>
            <button
              type="button"
              :disabled="creating"
              class="ms-3"
              @click="removing = null"
            >
              {{ t('VIDEO_CONFERENCE.MEET.CANCEL') }}
            </button>
          </div>
          <div v-else class="flex flex-wrap gap-2">
            <button
              type="button"
              :disabled="creating || Boolean(starting)"
              data-testid="meet-enter"
              class="rounded-lg bg-n-blue-9 px-3 py-2 text-sm font-semibold text-white hover:bg-n-blue-10 disabled:opacity-50"
              @click="enterRoom(room)"
            >
              {{
                starting === room.meeting_id
                  ? t('VIDEO_CONFERENCE.MEET.OPENING')
                  : t('VIDEO_CONFERENCE.MEET.ENTER')
              }}
            </button>
            <button
              type="button"
              data-testid="meet-copy"
              class="rounded-lg border border-n-weak px-3 py-2 text-sm font-semibold text-n-blue-11"
              @click="copyInvite(room)"
            >
              {{
                copied === room.meeting_id
                  ? t('VIDEO_CONFERENCE.MEET.COPIED')
                  : t('VIDEO_CONFERENCE.MEET.COPY')
              }}
            </button>
            <button
              type="button"
              :disabled="creating || Boolean(starting)"
              data-testid="meet-edit"
              class="rounded-lg border border-n-weak px-3 py-2 text-sm font-semibold"
              @click="setEditor(room)"
            >
              {{ t('VIDEO_CONFERENCE.MEET.EDIT') }}
            </button>
            <button
              type="button"
              :disabled="creating || Boolean(starting)"
              data-testid="meet-remove"
              class="rounded-lg px-3 py-2 text-sm font-semibold text-n-ruby-11"
              @click="removing = room.meeting_id"
            >
              {{ t('VIDEO_CONFERENCE.MEET.REMOVE') }}
            </button>
            <input
              readonly
              :aria-label="t('VIDEO_CONFERENCE.MEET.INVITE_URL')"
              :value="room.guest_url"
              class="min-w-0 grow rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2 text-sm"
            />
          </div>
        </li>
      </ul>
    </div>
  </section>
</template>
