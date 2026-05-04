import { createApp } from 'vue'
import { createPinia } from 'pinia'
import ElementPlus from 'element-plus'
import zhCn from 'element-plus/dist/locale/zh-cn.mjs'
import { Fold, ArrowDown, UserFilled, Odometer, Setting, User, Avatar } from '@element-plus/icons-vue'
import './styles/variables.css'
import './styles/global.css'
import './styles/list-layout.css'
import App from './App.vue'
import router from './router'

const app = createApp(App)

app.use(createPinia())
app.use(router)
app.use(ElementPlus, { locale: zhCn })

// 注册常用图标（支持字符串动态组件渲染和模板直接使用）
app.component('Fold', Fold)
app.component('ArrowDown', ArrowDown)
app.component('UserFilled', UserFilled)
app.component('Odometer', Odometer)
app.component('Setting', Setting)
app.component('User', User)
app.component('Avatar', Avatar)

app.mount('#app')
