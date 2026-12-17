<script setup lang="ts">
// 设置页分区卡片：统一图标 + 标题 + 可选动作，内容走默认插槽。
// 样式全部来自 styles.css 的全局设计系统，保证五个设置子组件完全一致。
defineProps<{
  title: string
  iconPaths: string[]
}>()
</script>

<template>
  <section class="settings-section">
    <header class="section-head">
      <span class="section-icon" aria-hidden="true">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
          <path v-for="(path, index) in iconPaths" :key="`section-icon-${index}`" :d="path" />
        </svg>
      </span>
      <span class="section-head-copy">
        <span class="section-title">{{ title }}</span>
      </span>
      <slot name="action" />
    </header>
    <div class="section-body">
      <slot />
    </div>
  </section>
</template>
