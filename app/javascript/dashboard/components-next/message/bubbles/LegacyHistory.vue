<script setup>
import { onBeforeUnmount, reactive } from 'vue';
import { downloadLegacyAttachment } from 'dashboard/api/inbox/conversation';
import BaseBubble from './Base.vue';
import { useMessageContext } from '../provider.js';

const { attachments, content, legacyAttachmentUnavailable } =
  useMessageContext();
const requests = new AbortController();
const downloading = reactive(new Set());
const unavailable = reactive(new Set());

onBeforeUnmount(() => requests.abort());

async function download({ id, filename, legacyDownloadUrl }) {
  downloading.add(id);
  unavailable.delete(id);
  try {
    const { data } = await downloadLegacyAttachment(legacyDownloadUrl, {
      signal: requests.signal,
    });
    if (requests.signal.aborted) return;

    const url = URL.createObjectURL(data);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  } catch (error) {
    if (!requests.signal.aborted) unavailable.add(id);
  } finally {
    downloading.delete(id);
  }
}
</script>

<template>
  <BaseBubble class="max-w-full px-4 py-3" data-bubble-name="legacy-history">
    <p v-if="content" class="m-0 whitespace-pre-wrap break-words">
      {{ content }}
    </p>
    <ul v-if="attachments.length" class="m-0 flex list-none flex-col gap-2 p-0">
      <li v-for="attachment in attachments" :key="attachment.id">
        <button
          type="button"
          class="max-w-full break-all rounded bg-n-alpha-2 px-2 py-1 text-start disabled:opacity-50"
          :disabled="downloading.has(attachment.id)"
          @click="download(attachment)"
        >
          {{
            $t('CONVERSATION.LEGACY_HISTORY_DOWNLOAD', {
              filename: attachment.filename,
            })
          }}
        </button>
        <p
          v-if="unavailable.has(attachment.id)"
          class="m-0 mt-1 text-xs text-n-slate-11"
          role="alert"
        >
          {{ $t('CONVERSATION.LEGACY_HISTORY_ATTACHMENT_UNAVAILABLE') }}
        </p>
      </li>
    </ul>
    <p v-if="legacyAttachmentUnavailable" class="m-0 text-xs text-n-slate-11">
      {{ $t('CONVERSATION.LEGACY_HISTORY_ATTACHMENT_UNAVAILABLE') }}
    </p>
    <p v-else-if="!content && !attachments.length" class="m-0 text-n-slate-11">
      {{ $t('CONVERSATION.NO_CONTENT') }}
    </p>
  </BaseBubble>
</template>
