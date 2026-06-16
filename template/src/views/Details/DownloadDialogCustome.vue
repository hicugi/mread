<script setup>
import { ref } from "vue";

import UiButton from "../../components/ui/Button.vue";

const { chapters } = defineProps({
  chapters: {
    default: () => [],
  },
});

const selectedChapter = ref("");
const downloadMode = ref("after");
const showCustomSelector = ref(false);

const $emit = defineEmits(["submit"]);

function handleSubmit() {
  $emit("submit", downloadMode.value, selectedChapter.value);
}
</script>

<template>
  <section class="p-detailsDownloadDialogCustome">
    <h3 class="p-detailsDownloadDialogCustome__title">
      <span>Custom Selection</span>
    </h3>

    <UiButton
      v-if="!showCustomSelector"
      size="large"
      @click="showCustomSelector = true"
    >
      Select Chapters
    </UiButton>

    <div v-else class="p-detailsDownloadDialogCustome__selector">
      <label class="p-detailsDownloadDialogCustome__label"
        >Starting Chapter</label
      >
      <select
        v-model="selectedChapter"
        class="p-detailsDownloadDialogCustome__select"
      >
        <option value="" disabled>Select a chapter</option>
        <option v-for="ch in chapters" :key="ch.name" :value="ch.name">
          {{ ch.name }}
        </option>
      </select>

      <div class="p-detailsDownloadDialogCustome__radios">
        <label>
          <input type="radio" v-model="downloadMode" value="after" />
          <span
            >Download chapters AFTER
            <strong>{{ selectedChapter }}</strong></span
          >
        </label>
        <label>
          <input type="radio" v-model="downloadMode" value="before" />
          <span
            >Download chapters BEFORE
            <strong>{{ selectedChapter }}</strong></span
          >
        </label>
      </div>

      <UiButton
        class="p-detailsDownloadDialogCustome__submit"
        size="large"
        @click="handleSubmit"
      >
        Download Selection
      </UiButton>
    </div>
  </section>
</template>

<style>
.p-detailsDownloadDialogCustome {
  --border-radius: 12px;

  margin-top: 40px;
  display: grid;
  grid-template-columns: 1fr;
}

.p-detailsDownloadDialogCustome__title {
  --color: #767575;

  position: relative;
  margin: 0 0 24px;
  font-size: 16px;
  line-height: 16px;
  letter-spacing: 1.2px;
  color: var(--color);
  text-align: center;
}
.p-detailsDownloadDialogCustome__title::before {
  position: absolute;
  left: 0;
  top: 50%;
  transform: translateY(-50%);
  background: #484847;
  width: 100%;
  height: 2px;
  content: "";
}

.p-detailsDownloadDialogCustome__title span {
  position: relative;
  padding: 0 8px;
  background: var(--dialog-bg-color);
  display: inline-block;
}

.p-detailsDownloadDialogCustome__label {
  margin-left: 7px;
  margin-bottom: 8px;
  display: block;
  font-size: 12px;
  line-height: 16px;
  color: #adaaaa;
}

.p-detailsDownloadDialogCustome__select {
  margin-bottom: 24px;
  width: 100%;
  padding: 16px 20px;
  border: none;
  border-radius: var(--border-radius);
  background: #201f1f;
  color: #fff;
  font-size: 16px;
  line-height: 24px;
}

.p-detailsDownloadDialogCustome__radios {
  margin-bottom: 24px;
  display: grid;
  row-gap: 12px;
}
.p-detailsDownloadDialogCustome__radios label {
  z-index: 0;
  position: relative;
  padding-left: 52px;
  height: 56px;
  display: flex;
  align-items: center;
  font-size: 16px;
  line-height: 24px;
}
.p-detailsDownloadDialogCustome__radios span::before {
  z-index: -1;
  position: absolute;
  left: 0;
  top: 0;
  border-radius: var(--border-radius);
  width: 100%;
  height: 100%;
  background: #201f1f;
  content: "";
}
.p-detailsDownloadDialogCustome__radios span::after {
  position: absolute;
  left: 16px;
  top: 50%;
  transform: translateY(-50%);
  border: 2px solid #484847;
  border-radius: 100%;
  width: 20px;
  height: 20px;
  box-sizing: border-box;
  content: "";
}

.p-detailsDownloadDialogCustome__radios input {
  display: none;
}

.p-detailsDownloadDialogCustome__radios input:checked + span::before {
  background-color: #26252a;
}
.p-detailsDownloadDialogCustome__radios input:checked + span::after {
  border-color: #9ea9fa;
  border-width: 6px;
}

.p-detailsDownloadDialogCustome__submit {
  width: 100%;
  display: block;
}
</style>
