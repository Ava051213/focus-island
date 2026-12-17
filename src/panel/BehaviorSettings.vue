<script setup lang="ts">
import { useSettings } from '../composables/useSettings'
import AppSwitch from './AppSwitch.vue'
import SettingsSection from './SettingsSection.vue'

const { settings } = useSettings()
</script>

<template>
  <SettingsSection
    title="专注与休息"
    :icon-paths="['M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z', 'M12 7v5l3 2']"
  >
    <div class="stepper-grid">
      <div class="stepper-cell">
        <span class="stepper-caption">专注</span>
        <div class="stepper-control">
          <button class="stepper-btn" @click="settings.focusDuration = Math.max(5, Math.floor((settings.focusDuration - 1) / 5) * 5)">−</button>
          <span class="stepper-number">
            <span class="stepper-value">{{ settings.focusDuration }}</span>
            <span class="stepper-unit">分</span>
          </span>
          <button class="stepper-btn" @click="settings.focusDuration = Math.min(120, Math.ceil((settings.focusDuration + 1) / 5) * 5)">+</button>
        </div>
      </div>
      <div class="stepper-cell">
        <span class="stepper-caption">休息</span>
        <div class="stepper-control">
          <button class="stepper-btn" @click="settings.breakDuration = Math.max(1, settings.breakDuration - 1)">−</button>
          <span class="stepper-number">
            <span class="stepper-value">{{ settings.breakDuration }}</span>
            <span class="stepper-unit">分</span>
          </span>
          <button class="stepper-btn" @click="settings.breakDuration = Math.min(30, settings.breakDuration + 1)">+</button>
        </div>
      </div>
    </div>

    <AppSwitch
      v-model="settings.notifications.sound"
      label="结束提示音"
    />
  </SettingsSection>
</template>
