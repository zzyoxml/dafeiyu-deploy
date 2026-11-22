/**
 * LLM 网关 TCP 转发器 · WSL 侧版
 *
 * 为什么放在 WSL 里跑（2026-11-21）：
 *   Windows 的 vEthernet 地址会因 WSL 网络重置而变化（172.17.144.1 -> 172.20.96.1…），
 *   且 Hyper-V 防火墙对「容器 -> Windows」入站默认拒绝，数据会在握手后被掐断
 *   （表现为 TCP 通、HTTP 超时）。
 *   容器经 docker 网桥 172.19.0.1:18902 访问本转发器，全程不出 WSL；
 *   唯一跨边界的一跳是本进程 -> Windows vEth:18901（Windows 上的 llm-forward.mjs，
 *   监听 0.0.0.0 并负责最后一跳 127.0.0.1:8326，因为 DSH 网关只绑本机回环）。
 *   start_llm_forward.sh 每分钟自愈：重新检测 vEth 地址并按需重启。
 *
 * 与 Windows 版 llm-forward.mjs 逻辑相同，只把地址改成环境变量可配。
 */

import net from 'node:net'
import fs from 'node:fs'

const LISTEN_HOST = process.env.DSH_FWD_HOST || '0.0.0.0'
const LISTEN_PORT = Number(process.env.DSH_FWD_PORT || '18902')
const TARGET_HOST = process.env.DSH_GW_HOST || '127.0.0.1'
const TARGET_PORT = Number(process.env.DSH_GW_PORT || '8326')

// [调试日志] 记录每条连接的握手与首字节，排查「容器->转发器数据被掐」问题
const LOG = (msg) => {
  try { fs.appendFileSync('/tmp/fwd-debug.log', `[${new Date().toISOString()}] ${msg}\n`) } catch {}
}

const server = net.createServer((client) => {
  LOG(`conn from ${client.remoteAddress}:${client.remotePort}`)
  const upstream = net.connect(TARGET_PORT, TARGET_HOST)
  upstream.on('connect', () => LOG(`upstream connected ${TARGET_HOST}:${TARGET_PORT}`))
  upstream.on('error', (e) => LOG(`upstream ERROR ${e.code || e.message}`))
  upstream.on('close', () => LOG('upstream close'))
  client.on('error', (e) => LOG(`client ERROR ${e.code || e.message}`))
  client.on('data', () => { if (!LOG._d1) { LOG._d1 = true; LOG('first client byte') } })
  upstream.once('data', () => LOG('first upstream byte'))

  client.on('error', () => {})
  upstream.on('error', () => { client.destroy() })

  client.pipe(upstream)
  upstream.pipe(client)

  const kill = () => { client.destroy(); upstream.destroy() }
  client.on('close', () => LOG('client close'))
  upstream.on('close', kill)
})

server.on('error', (err) => {
  if (err.code === 'EADDRINUSE') {
    // 已有实例在跑，正常退出即可
    process.exit(0)
  }
  console.error('forward error:', err.message)
  process.exit(1)
})

server.listen(LISTEN_PORT, LISTEN_HOST, () => {
  console.log(`forward ${LISTEN_HOST}:${LISTEN_PORT} -> ${TARGET_HOST}:${TARGET_PORT} ready`)
})