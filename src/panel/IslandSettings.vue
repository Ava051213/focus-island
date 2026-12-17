<script setup lang="ts">
import { useSettings, type IslandDisplayMode } from '../composables/useSettings'
import { invoke } from '@tauri-apps/api/core'
import AppSwitch from './AppSwitch.vue'
import SettingsSection from './SettingsSection.vue'

const { settings } = useSettings()

const displayModeOptions: Array<{ id: IslandDisplayMode; label: string; hint: string }> = [
  { id: 'resident', label: '常驻', hint: '一直在屏幕上' },
  { id: 'dock', label: '边缘停靠', hint: '贴边藏成一条，鼠标来了才展开' },
]

// 贴边参数写回后由主窗口的 watch 重新摆位（跨窗口同步驱动）
function resetPosition() {
  settings.value.islandEdge = 'top'
  settings.value.islandEdgeRatio = null
  void invoke('place_island', { edge: 'top', ratio: null })
}
</script>

<template>
  <SettingsSection
    title="灵动岛"
    :icon-paths="['M7 9h10a3 3 0 0 1 0 6H7a3 3 0 0 1 0-6z', 'M16 12h.01']"
  >
    <div class="settings-row">
      <span class="settings-row-label">显示方式</span>
      <div class="segmented" role="group" aria-label="灵动岛显示方式">
        <button
          v-for="opt in displayModeOptions"
          :key="opt.id"
          type="button"
          class="segment"
          :class="{ active: settings.islandDisplayMode === opt.id }"
          @click="settings.islandDisplayMode = opt.id"
          :title="opt.hint"
        >
          {{ opt.label }}
        </button>
      </div>
    </div>

    <AppSwitch
      v-if="settings.islandDisplayMode === 'resident'"
      v-model="settings.islandPeek"
      label="闲置时收起"
    />

    <div class="slider-row">
      <label class="slider-label">通透感</label>
      <input
        type="range"
        class="settings-slider"
        min="0"
        max="0.9"
        step="0.01"
        v-model.number="settings.islandOpacity"
        :style="{ '--fill': `${(settings.islandOpacity / 0.9) * 100}%` }"
      />
      <span class="slider-value">{{ Math.round(settings.islandOpacity * 100) }}%</span>
    </div>

    <div class="slider-row">
      <label class="slider-label">大小</label>
      <input
        type="range"
        class="settings-slider"
        min="0.5"
        max="1.5"
        step="0.1"
        v-model.number="settings.islandScale"
        :style="{ '--fill': `${((settings.islandScale - 0.5) / 1) * 100}%` }"
      />
      <span class="slider-value">{{ Math.round(settings.islandScale * 100) }}%</span>
    </div>

    <div class="settings-row">
      <span class="settings-row-label">位置</span>
      <button type="button" class="settings-btn" @click="resetPosition">回到默认位置</button>
    </div>
  </SettingsSection>
</template>
