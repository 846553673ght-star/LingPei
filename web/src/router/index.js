import { createRouter, createWebHistory } from 'vue-router'
import { useAppStore } from '@/stores/app'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/login/LoginView.vue'),
    meta: { noAuth: true }
  },
  {
    path: '/',
    component: () => import('@/layouts/DefaultLayout.vue'),
    redirect: '/dashboard',
    children: [
      {
        path: 'dashboard',
        name: 'Dashboard',
        component: () => import('@/views/dashboard/DashboardView.vue'),
        meta: { title: '工作台' }
      },
      {
        path: 'system/user',
        name: 'UserList',
        component: () => import('@/views/system/user/UserList.vue'),
        meta: { title: '用户管理' }
      },
      {
        path: 'system/role',
        name: 'RoleList',
        component: () => import('@/views/system/role/RoleList.vue'),
        meta: { title: '角色管理' }
      }
    ]
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

// 路由守卫：未登录跳转登录页
router.beforeEach(async (to, from, next) => {
  const appStore = useAppStore()
  appStore.setPageLoading(true)

  const token = localStorage.getItem('lingpei_token')
  if (to.meta && to.meta.noAuth) {
    // 登录页等无需认证的页面直接放行
    next()
  } else if (!token) {
    // 未登录，跳转登录页
    next('/login')
  } else {
    // 已登录 — 尝试校验 token 有效性，确保 userInfo 已加载
    try {
      const { useAuthStore } = await import('@/stores/auth')
      const authStore = useAuthStore()
      if (!authStore.userInfo) {
        await authStore.getUserInfo()
      }
      next()
    } catch {
      // token 无效，清除并跳转登录页
      localStorage.removeItem('lingpei_token')
      next('/login')
    }
  }
})

router.afterEach(() => {
  const appStore = useAppStore()
  appStore.setPageLoading(false)
})

export default router
