import { createApp } from 'vue'
import PanelApp from './PanelApp.vue'
import '../styles.css'

// 清单窗口入口（index.html）。
// 岛窗口走独立入口 island.html，泡泡走 bubble.html，三者互不加载对方的代码。
createApp(PanelApp).mount('#app')
