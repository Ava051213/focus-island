<script setup lang="ts">
import { useSettings, presetThemes, CUSTOM_THEME_ID, type ColorMode } from '../composables/useSettings'
import { useRewardUnlocks } from '../composables/useWeeklyGoals'
import SettingsSection from './SettingsSection.vue'

const { settings } = useSettings()
const { unlockedRewards } = useRewardUnlocks()

const colorModeOptions: Array<{ id: ColorMode; label: string }> = [
  { id: 'dark', label: '深色' },
  { id: 'light', label: '浅色' },
  { id: 'system', label: '跟随系统' },
]

function switchColorMode(mode: ColorMode) {
  if (settings.value.colorMode === mode) return
  settings.value.colorMode = mode
}

function isThemeLocked(theme: (typeof presetThemes)[number]): boolean {
  return !!theme.rewardId && !unlockedRewards.value.some(id => id === theme.rewardId)
}

function pickTheme(id: string, locked?: boolean) {
  if (locked) return
  settings.value.activeThemeId = id
}

// 自定义取色：选色即启用自定义主题
function pickCustomColor(e: Event) {
  const value = (e.target as HTMLInputElement).value
  settings.value.customFocusColor = value
  settings.value.activeThemeId = CUSTOM_THEME_ID
}
</script>

<template>
  <SettingsSection
    title="外观"
    :icon-paths="['M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z', 'M12 3v18']"
  >
    <div class="settings-row">
      <span class="settings-row-label">颜色模式</span>
      <div class="segmented" role="group" aria-label="主题模式">
        <button
          v-for="option in colorModeOptions"
          :key="option.id"
          type="button"
          class="segment"
          :class="{ active: settings.colorMode === option.id }"
          @click="switchColorMode(option.id)"
        >
          {{ option.label }}
        </button>
      </div>
    </div>

    <div class="theme-grid">
      <button
        v-for="theme in presetThemes"
        :key="theme.id"
        class="theme-card"
        :class="{ active: settings.activeThemeId === theme.id, locked: isThemeLocked(theme) }"
        :disabled="isThemeLocked(theme)"
        :title="isThemeLocked(theme) ? '完成本周目标后解锁' : theme.name"
        @click="pickTheme(theme.id, isThemeLocked(theme))"
      >
        <span class="theme-strip">
          <i :style="{ background: theme.focusColor }"></i>
          <i :style="{ background: theme.breakColor }"></i>
          <i :style="{ background: theme.idleColor }"></i>
        </span>
        <span class="theme-name">{{ theme.name }}</span>
        <span v-if="isThemeLocked(theme)" class="theme-flag">未解锁</span>
        <span v-else-if="settings.activeThemeId === theme.id" class="theme-flag check">✓</span>
      </button>

      <button
        class="theme-card"
        :class="{ active: settings.activeThemeId === CUSTOM_THEME_ID }"
        @click="settings.activeThemeId = CUSTOM_THEME_ID"
      >
        <span class="theme-strip">
          <i :style="{ background: settings.customFocusColor || '#888888' }"></i>
          <i class="strip-dim"></i>
          <i class="strip-dim"></i>
        </span>
        <span class="theme-name">自定义</span>
        <span
          v-if="settings.activeThemeId === CUSTOM_THEME_ID"
          class="theme-flag check"
        >✓</span>
        <input
          type="color"
          class="color-input"
          :value="settings.customFocusColor || '#f0682e'"
          title="选一个主色"
          @click.stop
          @input="pickCustomColor"
        />
      </button>
    </div>
  </SettingsSection>
</template>
