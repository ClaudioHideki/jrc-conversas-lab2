<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';
import API from 'dashboard/api/serviceDeskResources';

const props = defineProps({
  accountId: { type: String, required: true },
  asset: { type: Object, required: true },
  fields: { type: Array, required: true },
});
const files = ref([]);
const busy = ref(false);
const error = ref(false);
const controller = new AbortController();

onBeforeUnmount(() => controller.abort());

const run = async operation => {
  if (busy.value) return;
  busy.value = true;
  error.value = false;
  try {
    await operation();
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};
const read = async () => {
  const data = await API.assetFiles(
    props.accountId,
    props.asset.id,
    controller.signal
  );
  files.value = data.items;
};
onMounted(() => run(read));

const upload = (field, event) => {
  const [file] = event.target.files;
  event.target.value = '';
  if (!file) return;
  run(async () => {
    await API.addAssetFile(
      props.accountId,
      props.asset.id,
      field,
      file,
      controller.signal
    );
    await read();
  });
};
const download = file =>
  run(async () => {
    const blob = await API.downloadAssetFile(
      props.accountId,
      props.asset.id,
      file.id,
      controller.signal
    );
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = file.filename;
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  });
</script>

<template>
  <section class="grid gap-3 border-y border-n-weak py-3 text-sm">
    <div class="flex items-center justify-between">
      <h4 class="font-semibold">
        {{ $t('JRC_SERVICE_DESK.ASSET_CATALOG.asset_files') }}
      </h4>
      <Button
        size="sm"
        variant="ghost"
        :disabled="busy"
        :label="$t('JRC_SERVICE_DESK.ASSET_CATALOG.refresh_files')"
        @click="run(read)"
      />
    </div>
    <label v-for="field in fields" :key="field.key" class="grid gap-1">
      {{ field.name }}
      <input
        v-if="asset.permissions.update && asset.state !== 'retired'"
        type="file"
        :disabled="busy"
        @change="upload(field.key, $event)"
      />
    </label>
    <ul class="grid gap-1">
      <li
        v-for="file in files"
        :key="file.id"
        class="flex flex-wrap items-center gap-2"
      >
        <span>{{ file.filename }}</span>
        <Button
          v-if="file.ready"
          size="sm"
          variant="ghost"
          :disabled="busy"
          :label="$t('JRC_SERVICE_DESK.ASSET_CATALOG.download_file')"
          @click="download(file)"
        />
        <span v-else class="text-n-slate-11">{{
          $t('JRC_SERVICE_DESK.ASSET_CATALOG.file_not_released')
        }}</span>
      </li>
    </ul>
    <p v-if="error" role="alert">
      {{ $t('JRC_SERVICE_DESK.ASSET_CATALOG.asset_file_error') }}
    </p>
  </section>
</template>
