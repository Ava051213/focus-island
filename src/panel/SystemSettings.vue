<script setup lang="ts">
import { computed, onMounted, watch } from 'vue'
import { useSettings } from '../composables/useSettings'
import { shortcutError } from '../composables/useShortcut'
import {
  permissionState,
  refreshNotificationPermission,
} from '../composables/useSystemNotify'
import AppSwitch from './AppSwitch.vue'
import SettingsSection from './SettingsSection.vue'
import ShortcutRecorder from './ShortcutRecorder.vue'

const { settings, autostartError } = useSettings()

const permissionText = computed(() => {
  switch (permissionState.value) {
    case 'granted': return '已允许'
    case 'denied': return '未授权'
    case 'unavailable': return '仅桌面版可用'
    default: return '未知'
  }
})

const permissionClass = computed(() => {
  if (permissionState.value === 'granted') return 'ok'
  if (permissionState.value === 'denied') return 'danger'
  return ''
})

function clearShowWindow() {
  settings.value.shortcuts.showWindow = ''
}

onMounted(() => {
  void refreshNotificationPermission()
})

// 重新打开通知开关时刷新一次权限状态，不主动反复申请
watch(
  () => settings.value.notifications.enabled,
  (enabled) => {
    if (enabled) void refreshNotificationPermission()
  },
)
</script>

<template>
  <SettingsSection
    title="快捷键"
    :icon-paths="[
      'M4 6h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z',
      'M7 10h.01', 'M11 10h.01', 'M15 10h.01', 'M7 14h10',
    ]"
  >
    <AppSwitch
      v-model="settings.shortcuts.enabled"
      label="启用全局快捷键"
    />

    <div class="settings-row">
      <span class="settings-row-label">开始 / 暂停</span>
      <ShortcutRecorder
        v-model="settings.shortcuts.toggleTimer"
        :disabled="!settings.shortcuts.enabled"
      />
    </div>

    <div class="settings-row">
      <span class="settings-row-label">快速记一条</span>
      <div class="settings-row-actions">
        <ShortcutRecorder
          v-model="settings.shortcuts.showWindow"
          placeholder="未设置"
          :disabled="!settings.shortcuts.enabled"
        />
        <button
          v-if="settings.shortcuts.showWindow"
          class="settings-link"
          @click="clearShowWindow"
        >
          清除
        </button>
      </div>
    </div>

    <p v-if="shortcutError" class="error-text">{{ shortcutError }}</p>
  </SettingsSection>

  <SettingsSection
    title="托盘与启动"
    :icon-paths="['M12 3v9', 'M6.3 6.3a8 8 0 1 0 11.4 0']"
  >
    <AppSwitch
      v-model="settings.tray.closeToTray"
      label="关闭窗口时隐藏到托盘"
    />
    <AppSwitch
      v-model="settings.autoLaunch"
      label="开机自动启动"
      :error="autostartError ?? undefined"
    />
  </SettingsSection>

  <SettingsSection
    title="系统通知"
    :icon-paths="[
      'M18 8a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9z',
      'M10 21h4',
    ]"
  >
    <AppSwitch
      v-model="settings.notifications.enabled"
      label="阶段结束发系统通知"
    />

    <div class="settings-row">
      <span class="settings-row-label">系统通知权限</span>
      <span class="status-badge" :class="permissionClass">{{ permissionText }}</span>
    </div>
    <p v-if="permissionState === 'denied'" class="error-text">
      需要在系统设置里允许「专注岛」发送通知；这里不会反复弹权限请求。
    </p>
  </SettingsSection>
</template>
