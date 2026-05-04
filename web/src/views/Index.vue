<template>
  <el-container style="height: 100vh">
    <el-header style="display: flex; align-items: center; justify-content: center; border-bottom: 1px solid var(--lp-border-color)">
      <h2>灵配 LingPei</h2>
    </el-header>
    <el-main style="display: flex; align-items: center; justify-content: center; flex-direction: column">
      <el-result icon="success" title="项目启动成功" sub-title="后端 Spring Boot 3.x + 前端 Vue 3 + Element Plus">
        <template #extra>
          <el-button type="primary" @click="checkHealth">检查后端健康状态</el-button>
        </template>
      </el-result>
      <p v-if="healthStatus" style="margin-top: 16px; color: var(--el-color-primary)">
        {{ healthStatus }}
      </p>
    </el-main>
  </el-container>
</template>

<script setup>
import { ref } from 'vue'
import request from '@/api/request'

const healthStatus = ref('')

async function checkHealth() {
  try {
    const res = await request.get('/health')
    healthStatus.value = `后端连接正常 — 状态: ${res.status} | 时间: ${res.timestamp}`
  } catch {
    healthStatus.value = '后端连接失败，请确认服务已启动'
  }
}
</script>
