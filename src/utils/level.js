import { LEVEL_FIRST_EXP, LEVEL_GROWTH, LEVEL_CAP } from '../config/constants.js'

const need = [0, LEVEL_FIRST_EXP]
for (let i = 2; i <= LEVEL_CAP; i++) {
  need[i] = Math.round(need[i - 1] * LEVEL_GROWTH)
}

export function expToReach(level) {
  const l = Math.max(1, Math.min(LEVEL_CAP, Math.floor(level)))
  return need[l]
}

export function applyExp(level, exp, gained) {
  let lv = Math.max(0, Math.floor(level))
  let xp = Math.max(0, Math.floor(exp)) + Math.max(0, Math.floor(gained))
  while (lv < LEVEL_CAP && xp >= need[lv + 1]) {
    xp -= need[lv + 1]
    lv += 1
  }
  return { level: lv, exp: xp, next: lv < LEVEL_CAP ? need[lv + 1] : null }
}

export function levelProgress(level, exp) {
  if (level >= LEVEL_CAP) return 1
  return Math.min(1, exp / need[level + 1])
}
