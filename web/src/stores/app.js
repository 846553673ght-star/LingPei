import { defineStore } from 'pinia'
import { ref } from 'vue'

export const useAppStore = defineStore('app', () => {
  const title = ref('灵配 LingPei')
  const sidebarCollapsed = ref(false)
  const pageLoading = ref(false)

  function toggleSidebar() {
    sidebarCollapsed.value = !sidebarCollapsed.value
  }

  function setPageLoading(val) {
    pageLoading.value = val
  }

  return { title, sidebarCollapsed, pageLoading, toggleSidebar, setPageLoading }
})
