<script setup lang="ts">
import { computed, ref } from 'vue'
import { useSettings } from '../composables/useSettings'
import { useAi } from '../composables/useAi'
import AppSwitch from './AppSwitch.vue'
import SettingsSection from './SettingsSection.vue'

const { settings } = useSettings()
const { testProvider } = useAi()

// 低频配置默认收起，只留一行状态
const aiOpen = ref(false)

const aiSummary = computed(() =>
  [
    settings.value.aiSiliconKey ? '硅基流动已配' : '硅基流动未配',
    settings.value.aiApiKey ? '智谱已配' : '智谱未配',
    settings.value.aiAutoEnabled ? '自动建议开' : '自动建议关',
  ].join(' · '),
)

const testingProvider = ref<'' | 'silicon' | 'zhipu'>('')
const testMessages = ref<{ silicon: string; zhipu: string }>({ silicon: '', zhipu: '' })

async function runAiTest(id: 'silicon' | 'zhipu') {
  if (testingProvider.value) return
  testingProvider.value = id
  testMessages.value = { ...testMessages.value, [id]: '' }
  const result = await testProvider(id)
  testMessages.value = {
    ...testMessages.value,
    [id]: result.ok ? `已连接，用时 ${(result.ms / 1000).toFixed(1)} 秒` : result.message,
  }
  testingProvider.value = ''
}
</script>

<template>
  <SettingsSection
    title="未晚"
    :icon-paths="[
      'M12 3l1.8 4.2L18 9l-4.2 1.8L12 15l-1.8-4.2L6 9l4.2-1.8L12 3z',
      'M19 15l.8 1.8L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-1.2L19 15z',
    ]"
  >
    <template #action>
      <button class="section-link" :class="{ open: aiOpen }" @click="aiOpen = !aiOpen">
        {{ aiOpen ? '收起' : '更多设置' }}
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">
          <path d="M6 9l6 6 6-6" />
        </svg>
      </button>
    </template>

    <p v-if="!aiOpen" class="section-summary">{{ aiSummary }}</p>

    <template v-if="aiOpen">
      <div class="section-subtitle">硅基流动</div>
      <div class="field-row">
        <span class="field-label">API Key</span>
        <input
          v-model="settings.aiSiliconKey"
          class="settings-input"
          type="password"
          placeholder="硅基流动 API Key"
          autocomplete="off"
          spellcheck="false"
        />
        <button
          class="settings-btn"
          :disabled="testingProvider === 'silicon'"
          @click="runAiTest('silicon')"
        >
          {{ testingProvider === 'silicon' ? '测试中' : '测试' }}
        </button>
      </div>
      <div class="field-row">
        <span class="field-label">模型</span>
        <input
          v-model="settings.aiSiliconModel"
          class="settings-input"
          type="text"
          placeholder="Qwen/Qwen3-8B"
          spellcheck="false"
        />
      </div>
      <p v-if="testMessages.silicon" class="field-result">{{ testMessages.silicon }}</p>

      <div class="section-subtitle">智谱</div>
      <div class="field-row">
        <span class="field-label">API Key</span>
        <input
          v-model="settings.aiApiKey"
          class="settings-input"
          type="password"
          placeholder="智谱开放平台 API Key"
          autocomplete="off"
          spellcheck="false"
        />
        <button
          class="settings-btn"
          :disabled="testingProvider === 'zhipu'"
          @click="runAiTest('zhipu')"
        >
          {{ testingProvider === 'zhipu' ? '测试中' : '测试' }}
        </button>
      </div>
      <div class="field-row">
        <span class="field-label">模型</span>
        <input
          v-model="settings.aiModel"
          class="settings-input"
          type="text"
          placeholder="glm-4.7-flash"
          spellcheck="false"
        />
      </div>
      <p v-if="testMessages.zhipu" class="field-result">{{ testMessages.zhipu }}</p>

      <AppSwitch
        v-model="settings.aiAutoEnabled"
        label="自动生成建议"
      />
    </template>
  </SettingsSection>
</template>
