import { createApp } from 'vue'
import '../styles.css'
import Island from '../components/Island.vue'

// 灵动岛独立入口：只挂 Island，不加载清单页任何页面/数据层/AI 模块。
// 之前 index.html 的 App.vue 同时静态 import 了 PanelApp，
// 导致 360×42 的岛也要解析整个清单应用的 JS（约 270KB）。
createApp(Island).mount('#app')
