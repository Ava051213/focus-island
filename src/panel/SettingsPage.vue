<script setup lang="ts">
import { ref } from 'vue'
import AboutDialog from './AboutDialog.vue'
import IslandSettings from './IslandSettings.vue'
import AppearanceSettings from './AppearanceSettings.vue'
import BehaviorSettings from './BehaviorSettings.vue'
import SystemSettings from './SystemSettings.vue'
import AiSettings from './AiSettings.vue'
import { useUpdateCheck } from '../composables/useUpdateCheck'

const emit = defineEmits<{ back: [] }>()

const showAbout = ref(false)
const { hasUpdate } = useUpdateCheck()

function goBack() {
  showAbout.value = false
  emit('back')
}
</script>

<template>
  <div class="settings-page slim-scroll" :class="{ blurred: showAbout }">
    <header class="settings-toolbar">
      <button class="icon-btn" aria-label="返回" @click="goBack">
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
          <path d="M19 12H5M12 19l-7-7 7-7" />
        </svg>
      </button>
      <div class="settings-toolbar-copy">
        <span class="settings-toolbar-title">偏好设置</span>
      </div>
      <button class="icon-btn about-btn" aria-label="关于" @click="showAbout = true">
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">
          <circle cx="12" cy="12" r="9" />
          <path d="M12 11v5M12 7.5h.01" />
        </svg>
        <span v-if="hasUpdate" class="update-dot" title="有新版本"></span>
      </button>
    </header>

    <div class="settings-content">
      <IslandSettings />
      <AppearanceSettings />
      <BehaviorSettings />
      <SystemSettings />
      <AiSettings />
    </div>
  </div>

  <!-- 关于弹窗 -->
  <AboutDialog v-if="showAbout" @close="showAbout = false" />
</template>

<style scoped>
@reference "../styles.css";

.settings-page {
  flex: 1;
  display: flex;
  flex-direction: column;
  overflow-y: auto;
  color: var(--text-title);
}

.settings-toolbar {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--set-divider);
  flex-shrink: 0;
}

.settings-toolbar-copy {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
  flex: 1;
}

.settings-toolbar-title {
  font-size: 14px;
  font-weight: 600;
  line-height: 1.25;
  color: var(--text-title);
}

.about-btn {
  position: relative;
}

.update-dot {
  position: absolute;
  top: 3px;
  right: 3px;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--color-danger);
  box-shadow: 0 0 0 2px var(--surface-dialog);
}

.settings-content {
  display: flex;
  flex-direction: column;
  padding: 0 16px 24px;
}

/* 毛玻璃模糊效果 */
.settings-page.blurred {
  filter: blur(8px);
  opacity: 0.7;
  transition: filter 0.2s ease-out, opacity 0.2s ease-out;
}
</style>
